#!/usr/bin/env bash
#
# Tests for release_macos.sh. git is real, against a throwaway remote; GitHub
# and Sparkle's signing tool are stubs that record how they were called.
# Nothing leaves this machine. macOS only.
set -uo pipefail

readonly SCRIPTS="$(cd "$(dirname "$0")" && pwd)"
failures=0
boxes=()
trap 'rm -rf ${boxes[@]+"${boxes[@]}"}' EXIT

quiet_git() { git -c init.defaultBranch=main "$@" >/dev/null 2>&1; }

executable() {
  printf '#!/usr/bin/env bash\n%s\n' "$2" > "$1"
  chmod +x "$1"
}

# A remote whose main holds the feed (with a Windows entry already in it) and a
# working checkout of it, standing where the build has just left a DMG.
sandbox() {
  box="$(mktemp -d)"
  boxes+=("$box")
  repo="$box/repo"
  export CALLS="$box/calls"
  : > "$CALLS"
  mkdir -p "$box/bin" "$box/home"
  quiet_git init --bare "$box/origin.git"
  quiet_git clone "$box/origin.git" "$repo"
  git -C "$repo" config user.email test@example.com
  git -C "$repo" config user.name Test
  mkdir -p "$repo/scripts" "$repo/build/publish/flutter" "$repo/macos/Pods/Sparkle/bin"
  cp "$SCRIPTS/release_macos.sh" "$SCRIPTS/update_appcast.py" "$repo/scripts/"
  printf 'name: iris\nversion: 1.10.0+16\n' > "$repo/pubspec.yaml"
  printf 'build/\nmacos/Pods/\n' > "$repo/.gitignore"
  cat > "$repo/appcast.xml" <<'EOF'
<?xml version='1.0' encoding='UTF-8'?>
<rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle" version="2.0">
    <channel>
        <title>Iris</title>
        <item>
            <enclosure url="https://example/w.exe" sparkle:os="windows" />
        </item>
    </channel>
</rss>
EOF
  quiet_git -C "$repo" checkout -b main
  quiet_git -C "$repo" add -A
  quiet_git -C "$repo" commit -m start
  quiet_git -C "$repo" push -u origin main
  quiet_git -C "$repo" tag v1.10.0
  quiet_git -C "$repo" push origin v1.10.0
  dmg_holds 1.10.0 16
  git -C "$repo" rev-parse HEAD > "$repo/build/publish/flutter/Iris.dmg.commit"
  executable "$repo/macos/Pods/Sparkle/bin/generate_keys" 'echo "${KEYCHAIN_KEY:-appkey}"'
  executable "$box/bin/hdiutil" 'echo "hdiutil $*" >> "$CALLS"
[ "$1" = attach ] || exit 0
read -r short build minimum key < "$2"
contents="$4/Iris.app/Contents"
mkdir -p "$contents"
cat > "$contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleShortVersionString</key><string>$short</string>
<key>CFBundleVersion</key><string>$build</string>
<key>LSMinimumSystemVersion</key><string>$minimum</string>
<key>SUPublicEDKey</key><string>$key</string>
</dict></plist>
PLIST'
  executable "$box/bin/xcrun" 'echo "xcrun $*" >> "$CALLS"; [ -z "${NOT_STAPLED:-}" ]'
  executable "$repo/macos/Pods/Sparkle/bin/sign_update" \
    'echo "sign_update $*" >> "$CALLS"; echo "${SIGNED:-sparkle:edSignature=\"sig==\" length=\"3\"}"'
  executable "$box/bin/gh" 'echo "gh $* token=${GH_TOKEN:-}" >> "$CALLS"
case "$1 $2" in
  "auth token") echo owner-token ;;
  "release view")
    [ -z "${GITHUB_DOWN:-}" ] || { echo "HTTP 502: bad gateway" >&2; exit 1; }
    [ -n "${RELEASE_EXISTS:-}${PUBLISHED_DMG:-}" ] || { echo "release not found" >&2; exit 1; }
    case "$*" in *assets*) [ -z "${PUBLISHED_DMG:-}" ] || printf "Iris.dmg\niris-setup.exe\n" ;; esac ;;
  "release download")
    while [ "$1" != --dir ]; do shift; done
    echo "$PUBLISHED_DMG" > "$2/Iris.dmg" ;;
  "release upload") [ -z "${UPLOAD_FAILS:-}" ] ;;
esac'
}

dmg_holds() {
  printf '%s %s 12.0 appkey\n' "$1" "$2" > "$repo/build/publish/flutter/Iris.dmg"
}

# Puts a macOS entry for the given build and tag into the feed on main.
feed_holds() {
  python3 "$repo/scripts/update_appcast.py" --appcast "$repo/appcast.xml" --os macos \
    --version 1.0.0 --build "$1" --ed-signature old --length 1 --pub-date x \
    --url "https://github.com/LarryHsiao/Iris/releases/download/$2/Iris.dmg" >/dev/null
  quiet_git -C "$repo" commit -am feed
  quiet_git -C "$repo" push origin main
  quiet_git -C "$repo" reset --hard HEAD~1
}

# Runs the release in the sandbox: first the variables, then --, then arguments.
run() {
  local vars=()
  while [ "$1" != -- ]; do vars+=("$1"); shift; done
  shift
  env -i PATH="$box/bin:/usr/bin:/bin" HOME="$box/home" CALLS="$CALLS" \
    ${vars[@]+"${vars[@]}"} bash "$repo/scripts/release_macos.sh" "$@" > "$box/out" 2>&1
  status=$?
}

check() {
  if eval "$2"; then
    echo "ok   $1"
  else
    echo "FAIL $1"
    sed 's/^/       /' "$box/out" | tail -5
    failures=$((failures + 1))
  fi
}

called() { grep -q -- "$1" "$CALLS"; }
said() { grep -q -- "$1" "$box/out"; }
feed() { git -C "$box/origin.git" show main:appcast.xml; }
published() { feed | grep -q 'sparkle:os="macos"'; }

sandbox; run -- refs/heads/flutter
check "not a tag: does nothing, successfully" '[ $status -eq 0 ] && ! called "gh" && ! published'

sandbox; run -- v9.9.9
check "tag unlike pubspec: refused before GitHub" '[ $status -ne 0 ] && ! called "gh release" && ! published'

sandbox; rm "$repo/build/publish/flutter/Iris.dmg"; run -- v1.10.0
check "no DMG: nothing created or uploaded" '[ $status -ne 0 ] && ! called "gh release create" && ! called "gh release upload"'

sandbox
quiet_git -C "$repo" rm appcast.xml && quiet_git -C "$repo" commit -m nofeed && quiet_git -C "$repo" push
quiet_git -C "$repo" tag -f v1.10.0 && quiet_git -C "$repo" push -f origin v1.10.0
run -- v1.10.0
check "main without a feed: refused before GitHub" '[ $status -ne 0 ] && ! called "gh release" && said "no appcast.xml"'

sandbox; run SIGNED=garbage -- v1.10.0
check "unreadable signature: nothing uploaded" '[ $status -ne 0 ] && ! called "gh release upload" && ! published'

sandbox
echo unfinished > "$repo/notes.txt"; head_before="$(git -C "$repo" rev-parse HEAD)"
run -- refs/tags/v1.10.0
check "release: succeeds" '[ $status -eq 0 ]'
check "release: creates it from the existing tag only" 'called "gh release create v1.10.0.*--verify-tag"'
check "release: uploads the DMG without overwriting" 'called "gh release upload v1.10.0 build/publish/flutter/Iris.dmg" && ! called "clobber"'
check "release: checks the notarization ticket" 'called "xcrun stapler validate"'
check "release: feed states the lowest system" 'feed | grep -q "<sparkle:minimumSystemVersion>12.0</sparkle:minimumSystemVersion>"'
check "release: feed names version, build and signature" 'feed | grep -q "<sparkle:version>16</sparkle:version>" && feed | grep -q "sig==" && feed | grep -q "releases/download/v1.10.0/Iris.dmg"'
check "release: keeps the Windows entry" 'feed | grep -q "w.exe"'
check "release: leaves the working folder alone" '[ -f "$repo/notes.txt" ] && [ "$(git -C "$repo" rev-parse HEAD)" = "$head_before" ] && [ "$(git -C "$repo" worktree list | wc -l)" -eq 1 ]'
check "release: uses the owner sign-in when none is given" 'called "gh auth token --user LarryHsiao" && called "release upload.*token=owner-token"'

sandbox; run GH_TOKEN=agent-token RELEASE_EXISTS=1 -- v1.10.0
check "existing release: uploads without creating" '[ $status -eq 0 ] && ! called "gh release create" && called "release upload.*token=agent-token"'

sandbox; run UPLOAD_FAILS=1 -- v1.10.0
check "failed upload: the feed is not touched" '[ $status -ne 0 ] && ! published'

sandbox
executable "$box/origin.git/hooks/pre-receive" '[ -f "$GIT_DIR/rejected-once" ] && exit 0; touch "$GIT_DIR/rejected-once"; exit 1'
run -- v1.10.0
check "push refused once: tries again and publishes" '[ $status -eq 0 ] && published'

sandbox; executable "$box/origin.git/hooks/pre-receive" 'exit 1'; run -- v1.10.0
check "push always refused: fails, says so" '[ $status -ne 0 ] && ! published && said "could not push the feed"'

sandbox; run -- v1.10.0 --dry-run
check "dry run: succeeds and shows the entry" '[ $status -eq 0 ] && said "sparkle:version>16"'
check "dry run: neither GitHub nor the remote changes" '! called "gh release" && ! published'

sandbox
quiet_git -C "$repo" rm appcast.xml && quiet_git -C "$repo" commit -m nofeed && quiet_git -C "$repo" push
git -C "$repo" show HEAD~1:appcast.xml > "$repo/appcast.xml"
run -- v1.10.0 --dry-run
check "dry run before main has a feed: uses the local one, says so" '[ $status -eq 0 ] && said "main has no appcast.xml"'

sandbox; run PUBLISHED_DMG="1.10.0 16 12.0 appkey" -- v1.10.0
check "already uploaded: signs the published file, uploads nothing" '[ $status -eq 0 ] && called "gh release download" && ! called "gh release upload" && ! called "sign_update build/" && published'

sandbox; feed_holds 17 v1.11.0; run -- v1.10.0
check "newer build in the feed: refused before upload" '[ $status -ne 0 ] && ! called "gh release upload" && said "newer"'

sandbox; feed_holds 16 v1.9.9; run -- v1.10.0
check "same build under another tag: refused" '[ $status -ne 0 ] && ! called "gh release upload"'

sandbox; feed_holds 16 v1.10.0; run -- v1.10.0
check "running the same release again: allowed" '[ $status -eq 0 ]'

sandbox; dmg_holds 1.9.0 15; run -- v1.10.0
check "DMG of another version: refused" '[ $status -ne 0 ] && ! called "gh release upload" && said "1.9.0"'

sandbox; echo 0000000 > "$repo/build/publish/flutter/Iris.dmg.commit"; run -- v1.10.0
check "DMG built from another commit: refused" '[ $status -ne 0 ] && ! called "gh release upload"'

sandbox; run NOT_STAPLED=1 -- v1.10.0
check "DMG without a ticket: refused" '[ $status -ne 0 ] && ! called "gh release upload"'

sandbox; run KEYCHAIN_KEY=other -- v1.10.0
check "keychain key unlike the app's: refused" '[ $status -ne 0 ] && ! called "gh release upload" && said "key"'

sandbox; quiet_git -C "$repo" commit --allow-empty -m later; run -- v1.10.0
check "HEAD is not the tag: refused" '[ $status -ne 0 ] && ! called "gh release" && said "tag"'

sandbox; quiet_git -C "$repo" push origin :v1.10.0; run -- v1.10.0
check "tag not on the remote: refused" '[ $status -ne 0 ] && ! called "gh release"'

sandbox
quiet_git clone "$box/origin.git" "$box/other"
git -C "$box/other" config user.email o@example.com; git -C "$box/other" config user.name Other
executable "$repo/.git/hooks/pre-push" 'grep -q "release upload" "$CALLS" || exit 0
[ -f "$CALLS.moved" ] && exit 0; touch "$CALLS.moved"
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
cd "'"$box"'/other" && echo x > other.txt && git add other.txt && git commit -qm other && git push -q origin main'
run -- v1.10.0
check "main moves during the push: keeps both" '[ $status -eq 0 ] && published && git -C "$box/origin.git" show main:other.txt >/dev/null'

sandbox; run LC_ALL=zh_TW.UTF-8 -- v1.10.0
check "a Chinese locale still writes an English date" 'feed | grep -qE "<pubDate>(Mon|Tue|Wed|Thu|Fri|Sat|Sun), "'

sandbox; run -- tags/v1.10.0
check "TeamCity tags/ form is a tag" '[ $status -eq 0 ] && published'

sandbox; run -- v2-rewrite
check "a branch that begins with v is not a tag" '[ $status -eq 0 ] && ! called "gh"'

sandbox; run -- --dry-run v1.10.0
check "arguments out of order: refused, not skipped" '[ $status -ne 0 ]'

sandbox; run -- v1.10.0 --dry-run extra
check "an extra argument: refused" '[ $status -ne 0 ] && ! called "gh release"'

# The writer leaves half a file behind and fails, as a full disk would.
sandbox
printf '%s\n' 'import sys' 'path = sys.argv[sys.argv.index("--appcast") + 1]' \
  'open(path, "w").write("<rss><channel>")' 'sys.exit(1)' > "$repo/scripts/update_appcast.py"
feed_before="$(feed)"; run -- v1.10.0
check "the feed cannot be written: main is left as it was" '[ $status -ne 0 ] && [ "$(feed)" = "$feed_before" ] && said "could not write the feed"'

# main's feed turns unreadable between the first check and the push.
sandbox
quiet_git clone "$box/origin.git" "$box/other"
git -C "$box/other" config user.email o@example.com; git -C "$box/other" config user.name Other
executable "$repo/.git/hooks/pre-push" 'grep -q "release upload" "$CALLS" || exit 0
[ -f "$CALLS.moved" ] && exit 0; touch "$CALLS.moved"
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
cd "'"$box"'/other" && echo "<broken" > appcast.xml && git commit -qam broken && git push -q origin main'
run -- v1.10.0
check "the feed on main turns unreadable: stops, says so" '[ $status -ne 0 ] && said "cannot read the feed" && [ "$(feed)" = "<broken" ]'

sandbox; run GITHUB_DOWN=1 -- v1.10.0
check "GitHub cannot be asked: stops before uploading" '[ $status -ne 0 ] && ! called "gh release upload" && said "cannot ask GitHub"'

echo
[ "$failures" -eq 0 ] && echo "all passed" || echo "$failures failed"
exit "$failures"
