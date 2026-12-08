#!/usr/bin/env bash
#
# Publish the DMG that publish_macos.sh built: upload it to the GitHub release
# of a version tag, sign it for Sparkle and enter it in appcast.xml on main.
#
#   scripts/release_macos.sh <branch-or-tag> [--dry-run]
#
# Does nothing unless <branch-or-tag> is a vX.Y.Z tag, so a build agent can run
# it on every build (TeamCity: "%teamcity.build.branch%"). --dry-run signs and
# shows the feed change, and changes nothing on GitHub.
#
# Every installed app trusts the feed, so a release stops unless:
#   - the tag is pubspec.yaml's version, and is what is checked out and pushed
#   - the DMG was built from that commit, is notarized, carries that version,
#     and was made for the Sparkle key in this keychain
#   - the feed holds nothing newer
# A DMG already on the release is never replaced: it is downloaded, checked and
# entered in the feed, which is how a release that stopped half way is finished.
# Only the commit it was built from cannot be checked then.
#
# Needs: gh; the Sparkle private key in the login keychain; git set up to
# commit and to push to main; GH_TOKEN, or else a gh sign-in for the
# repository's owner. The feed is edited in a temporary worktree: the working
# folder is not touched.
set -euo pipefail

readonly OWNER="LarryHsiao"
readonly REPOSITORY="$OWNER/Iris"
readonly DMG="build/publish/flutter/Iris.dmg"
readonly SPARKLE_BIN="macos/Pods/Sparkle/bin"
readonly PUSH_ATTEMPTS=5

WORK_DIR=""
TREE=""
MOUNT=""
PUBLISHED=""

fail() {
  echo "error: $1" >&2
  exit 1
}

# A dry run may be made before the release is possible: it reports and goes on.
refuse() {
  [ -n "$DRY_RUN" ] || fail "$1"
  echo "note: a real release would stop here: $1"
}

cleanup() {
  [ -z "$MOUNT" ] || hdiutil detach "$MOUNT" -quiet >/dev/null 2>&1 || true
  [ -z "$TREE" ] || git worktree remove --force "$TREE" >/dev/null 2>&1 || true
  [ -z "$WORK_DIR" ] || rm -rf "$WORK_DIR"
}

parse_arguments() {
  [ $# -ge 1 ] && [ $# -le 2 ] && [[ "$1" != -* ]] \
    || fail "usage: release_macos.sh <branch-or-tag> [--dry-run]"
  DRY_RUN=""
  if [ $# -eq 2 ]; then
    [ "$2" = "--dry-run" ] || fail "unknown argument '$2'"
    DRY_RUN=1
  fi
  TAG="${1#refs/}"
  TAG="${TAG#tags/}"
}

# Sets VERSION, BUILD and URL, and checks the tag against pubspec.yaml.
read_version() {
  local line
  line="$(sed -nE 's/^version:[[:space:]]*([0-9]+\.[0-9]+\.[0-9]+\+[0-9]+).*/\1/p' pubspec.yaml)"
  [ -n "$line" ] || fail "no version x.y.z+n in pubspec.yaml"
  VERSION="${line%+*}"
  BUILD="${line#*+}"
  [ "$TAG" = "v$VERSION" ] || fail "tag $TAG is not pubspec.yaml's version $VERSION"
  URL="https://github.com/$REPOSITORY/releases/download/$TAG/Iris.dmg"
}

# An annotated tag lists itself and, with ^{}, the commit it names.
require_tag_here() {
  local listed commit
  listed="$(git ls-remote origin "refs/tags/$TAG" "refs/tags/$TAG^{}")"
  commit="$(awk 'END { print $1 }' <<<"$listed")"
  if [ -z "$commit" ]; then
    refuse "tag $TAG is not on the remote"
  elif [ "$commit" != "$(git rev-parse HEAD)" ]; then
    refuse "tag $TAG is not the commit checked out here"
  fi
}

# Named in full: a tag-only checkout would not otherwise update origin/main.
fetch_main() {
  git fetch --quiet origin "+refs/heads/main:refs/remotes/origin/main"
}

# A detached worktree of main as it now is on the remote.
open_main() {
  fetch_main
  TREE="$WORK_DIR/main"
  git worktree add --quiet --detach "$TREE" origin/main
  if [ ! -f "$TREE/appcast.xml" ]; then
    refuse "main has no appcast.xml; merge it into main first"
    cp appcast.xml "$TREE/appcast.xml"
    git -C "$TREE" add appcast.xml
  fi
}

# Found out before anything is uploaded. Branch protection still shows only on
# the real push.
require_push_access() {
  [ -n "$DRY_RUN" ] || git -C "$TREE" push --quiet --dry-run origin HEAD:main \
    || fail "cannot push to main"
}

sign_in() {
  if [ -z "${GH_TOKEN:-}" ]; then
    GH_TOKEN="$(gh auth token --user "$OWNER")" || fail "no gh sign-in for $OWNER"
  fi
  export GH_TOKEN
}

# The names of the files on the release; nothing when there is no release. Any
# other answer stops: "cannot tell" must not read as "not there".
release_assets() {
  local answer
  if answer="$(gh release view "$TAG" --repo "$REPOSITORY" \
      --json assets --jq '.assets[].name' 2>&1)"; then
    echo "$answer"
  elif [[ "$answer" != *"release not found"* ]]; then
    fail "cannot ask GitHub about $TAG: $answer"
  fi
}

# Sets ARTIFACT: what the feed will describe. A published file wins. A dry run
# does not ask GitHub, and so always describes the local file.
choose_artifact() {
  local assets=""
  ARTIFACT="$DMG"
  [ -n "$DRY_RUN" ] || assets="$(release_assets)"
  if grep -qx "Iris.dmg" <<<"$assets"; then
    PUBLISHED=1
    gh release download "$TAG" --repo "$REPOSITORY" --pattern Iris.dmg --dir "$WORK_DIR"
    ARTIFACT="$WORK_DIR/Iris.dmg"
    echo "note: $TAG already has Iris.dmg; entering that file in the feed"
    return
  fi
  [ -f "$DMG" ] || fail "no $DMG; run scripts/publish_macos.sh first"
  [ "$(cat "$DMG.commit" 2>/dev/null)" = "$(git rev-parse HEAD)" ] \
    || refuse "$DMG was not built from this commit, or was built with uncommitted changes"
}

app_value() {
  plutil -extract "$1" raw -o - "$MOUNT/Iris.app/Contents/Info.plist"
}

# Looks inside the DMG; sets MINIMUM_SYSTEM.
inspect_artifact() {
  local inside key
  xcrun stapler validate "$ARTIFACT" >/dev/null || fail "$ARTIFACT has no notarization ticket"
  MOUNT="$WORK_DIR/mount"
  hdiutil attach "$ARTIFACT" -mountpoint "$MOUNT" -nobrowse -readonly -quiet
  inside="$(app_value CFBundleShortVersionString)+$(app_value CFBundleVersion)"
  [ "$inside" = "$VERSION+$BUILD" ] || fail "the DMG holds $inside, not $VERSION+$BUILD"
  key="$(app_value SUPublicEDKey)"
  [ "$key" = "$("$SPARKLE_BIN/generate_keys" -p)" ] \
    || fail "the app's Sparkle key is not the key in this keychain; no client would accept it"
  MINIMUM_SYSTEM="$(app_value LSMinimumSystemVersion)"
  hdiutil detach "$MOUNT" -quiet
  MOUNT=""
}

# The build and address of the feed's macOS entry, if it has one.
feed_entry() {
  python3 - "$TREE/appcast.xml" <<'PY'
import sys
import xml.etree.ElementTree as ET

ns = "{http://www.andymatuschak.org/xml-namespaces/sparkle}"
for item in ET.parse(sys.argv[1]).getroot().iter("item"):
    enclosure = item.find("enclosure")
    if enclosure is not None and enclosure.get(ns + "os") == "macos":
        print(item.findtext(ns + "version"), enclosure.get("url"))
PY
}

refuse_downgrade() {
  local entry build url
  entry="$(feed_entry)" || fail "cannot read the feed on main"
  [ -n "$entry" ] || return 0
  read -r build url <<<"$entry"
  [ "$build" -le "$BUILD" ] || fail "the feed already offers a newer build ($build)"
  [ "$build" -ne "$BUILD" ] || [ "$url" = "$URL" ] \
    || fail "the feed already has build $BUILD from another release"
}

# Sets SIGNATURE and LENGTH.
sign_for_sparkle() {
  local signed
  signed="$("$SPARKLE_BIN/sign_update" "$ARTIFACT")"
  SIGNATURE="$(sed -nE 's/.*sparkle:edSignature="([^"]+)".*/\1/p' <<<"$signed")"
  LENGTH="$(sed -nE 's/.*length="([0-9]+)".*/\1/p' <<<"$signed")"
  [ -n "$SIGNATURE" ] && [ -n "$LENGTH" ] || fail "cannot read sign_update's answer: $signed"
}

# Each step fails by name: errexit is off while push_feed tries, and a broken
# feed must never be committed.
write_feed() {
  python3 scripts/update_appcast.py --appcast "$TREE/appcast.xml" --os macos \
    --version "$VERSION" --build "$BUILD" --minimum-system "$MINIMUM_SYSTEM" \
    --ed-signature "$SIGNATURE" --length "$LENGTH" \
    --pub-date "$(LC_ALL=C date -u '+%a, %d %b %Y %H:%M:%S +0000')" --url "$URL" \
    || fail "could not write the feed"
  xmllint --noout "$TREE/appcast.xml" || fail "could not write the feed: it is not valid XML"
}

# The other platform's job may have created the release already.
upload() {
  [ -z "$PUBLISHED" ] || return 0
  if ! gh release view "$TAG" --repo "$REPOSITORY" >/dev/null 2>&1; then
    gh release create "$TAG" --verify-tag --title "$TAG" --generate-notes \
      --repo "$REPOSITORY" || gh release view "$TAG" --repo "$REPOSITORY" >/dev/null
  fi
  gh release upload "$TAG" "$ARTIFACT" --repo "$REPOSITORY"
}

# One try, on main as it is now; each platform writes only its own entry.
try_push_feed() {
  fetch_main && git -C "$TREE" reset --quiet --hard origin/main || return 1
  refuse_downgrade
  write_feed
  git -C "$TREE" commit --quiet -m "chore: publish $TAG to the update feed" appcast.xml \
    && git -C "$TREE" push --quiet origin HEAD:main
}

push_feed() {
  local attempt
  for attempt in $(seq 1 "$PUSH_ATTEMPTS"); do
    if try_push_feed; then
      return
    fi
    echo "could not push (attempt $attempt of $PUSH_ATTEMPTS); trying again"
    sleep 1
  done
  fail "could not push the feed to main; the DMG is uploaded, the feed is not. Run this again."
}

preview() {
  write_feed
  git -C "$TREE" diff HEAD -- appcast.xml
  echo "==> Dry run: would upload $ARTIFACT to $TAG and push the feed change above."
}

main() {
  parse_arguments "$@"
  if [[ ! "$TAG" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "Not a version tag ($1); nothing to release."
    return
  fi
  cd "$(dirname "$0")/.."
  read_version
  require_tag_here
  WORK_DIR="$(mktemp -d)"
  trap cleanup EXIT
  open_main
  require_push_access
  [ -n "$DRY_RUN" ] || sign_in
  choose_artifact
  inspect_artifact
  refuse_downgrade
  sign_for_sparkle
  if [ -n "$DRY_RUN" ]; then
    preview
    return
  fi
  upload
  push_feed
  echo "==> Released $TAG"
}

main "$@"
