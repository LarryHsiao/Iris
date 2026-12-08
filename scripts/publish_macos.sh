#!/usr/bin/env bash
#
# Build a signed, notarized macOS DMG of the Flutter app. Publishes nothing.
# Adapted from Orthanc's script of the same name.
#
# Needs fvm (for the Flutter version pinned in .fvmrc), CocoaPods (for the
# updater plugin, which fetches Sparkle) and, optionally, create-dmg (hdiutil
# is used without it). Credentials come one of two ways.
#
# On your own Mac:
#   - a "Developer ID Application" identity in the login keychain
#   - the Vaultwarden item "apple-notarization" (username = Apple ID,
#     password = app-specific password), read through ~/.claude/hooks/secret.sh
#
# On a build agent, chosen when DEVELOPER_ID_CERT_BASE64 is set:
#   DEVELOPER_ID_CERT_BASE64    base64 of the Developer ID Application .p12
#   DEVELOPER_ID_CERT_PASSWORD  its password
#   NOTARY_API_KEY_BASE64       base64 of the App Store Connect API key .p8
#   NOTARY_API_KEY_ID           that key's id
#   NOTARY_API_ISSUER_ID        the issuer UUID (team keys only)
#   KEYCHAIN_PASSWORD           any value, for this build's own keychain
# Run one such build at a time per agent user: the keychain search list is
# shared by the whole account.
#
# Output: build/publish/flutter/Iris.dmg, there only once Apple has accepted
# it. Kept apart from the Swift app's build/publish/Iris.dmg. Beside it,
# Iris.dmg.commit names the commit built ("-dirty" with uncommitted changes),
# which release_macos.sh checks.
set -euo pipefail

readonly APPLE_TEAM_ID="2SX9WGZ5F8"
readonly APP_PATH="build/macos/Build/Products/Release/Iris.app"
readonly ENTITLEMENTS="macos/Runner/Release.entitlements"
readonly OUTPUT_DIR="build/publish/flutter"
readonly DMG_PATH="$OUTPUT_DIR/Iris.dmg"
# Built and notarized under another name, so DMG_PATH is never half done.
readonly DMG_DRAFT="$OUTPUT_DIR/Iris-draft.dmg"
readonly DMG_STAGE="$OUTPUT_DIR/dmg-stage"

fail() {
  echo "error: $1" >&2
  exit 1
}

# Set on a build agent; empty on your own Mac.
WORK_DIR=""
KEYCHAIN=""
PREVIOUS_KEYCHAINS=()

on_agent() {
  [ -n "${DEVELOPER_ID_CERT_BASE64:-}" ]
}

# Asked before the build, so a locked vault fails at once and not after it.
resolve_vault_credentials() {
  local apple_id password
  apple_id="$("$HOME/.claude/hooks/secret.sh" apple-notarization username)"
  password="$("$HOME/.claude/hooks/secret.sh" apple-notarization password)"
  [ -n "$apple_id" ] && [ -n "$password" ] \
    || fail "no Apple ID or password in the Vaultwarden item apple-notarization"
  NOTARY_AUTH=(--apple-id "$apple_id" --team-id "$APPLE_TEAM_ID" --password "$password")
}

require() {
  local name
  for name in "$@"; do
    [ -n "${!name:-}" ] || fail "environment variable $name is not set"
  done
}

# The agent's keychain list is put back and the secrets removed, however the
# script ends.
cleanup() {
  if [ -n "$KEYCHAIN" ]; then
    security list-keychains -d user -s "${PREVIOUS_KEYCHAINS[@]}" || true
    security delete-keychain "$KEYCHAIN" 2>/dev/null || true
  fi
  [ -z "$WORK_DIR" ] || rm -rf "$WORK_DIR"
}

# The list is restored from this, so a read that fails or comes back empty
# stops the script: restoring an empty list would drop the login keychain.
remember_keychains() {
  local listed line
  listed="$(security list-keychains -d user)" || fail "cannot read the keychain list"
  while read -r line; do
    line="${line#\"}"
    [ -z "$line" ] || PREVIOUS_KEYCHAINS+=("${line%\"}")
  done <<<"$listed"
  [ "${#PREVIOUS_KEYCHAINS[@]}" -gt 0 ] || fail "the keychain list is empty"
}

# Puts the certificate in a keychain of this build's own, searched first.
import_certificate() {
  remember_keychains
  KEYCHAIN="$WORK_DIR/build.keychain-db"
  base64 --decode <<<"$DEVELOPER_ID_CERT_BASE64" > "$WORK_DIR/cert.p12"
  security create-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN"
  security set-keychain-settings -lut 21600 "$KEYCHAIN"
  security unlock-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN"
  security import "$WORK_DIR/cert.p12" -k "$KEYCHAIN" \
    -P "$DEVELOPER_ID_CERT_PASSWORD" -T /usr/bin/codesign
  security set-key-partition-list -S apple-tool:,apple:,codesign: \
    -s -k "$KEYCHAIN_PASSWORD" "$KEYCHAIN" >/dev/null
  rm -f "$WORK_DIR/cert.p12"
  security list-keychains -d user -s "$KEYCHAIN" "${PREVIOUS_KEYCHAINS[@]}"
}

# notarytool takes an issuer only for team keys, and only as a UUID.
resolve_api_key() {
  local uuid='^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$'
  base64 --decode <<<"$NOTARY_API_KEY_BASE64" > "$WORK_DIR/notary.p8"
  NOTARY_AUTH=(--key "$WORK_DIR/notary.p8" --key-id "$NOTARY_API_KEY_ID")
  if [[ "${NOTARY_API_ISSUER_ID:-}" =~ $uuid ]]; then
    NOTARY_AUTH+=(--issuer "$NOTARY_API_ISSUER_ID")
  elif [ -n "${NOTARY_API_ISSUER_ID:-}" ]; then
    echo "warning: NOTARY_API_ISSUER_ID is not a UUID; left out" >&2
  fi
}

resolve_agent_credentials() {
  require DEVELOPER_ID_CERT_PASSWORD NOTARY_API_KEY_BASE64 \
    NOTARY_API_KEY_ID KEYCHAIN_PASSWORD
  trap cleanup EXIT
  WORK_DIR="$(mktemp -d)"
  import_certificate
  resolve_api_key
}

resolve_identity() {
  IDENTITY="$(security find-identity -v -p codesigning ${KEYCHAIN:+"$KEYCHAIN"} \
    | awk -v team="($APPLE_TEAM_ID)" \
        '/Developer ID Application/ && index($0, team) { print $2; exit }')"
  [ -n "$IDENTITY" ] || fail "no Developer ID Application identity for $APPLE_TEAM_ID"
}

# From a clean bundle: an incremental build keeps files an earlier run signed.
build_app() {
  rm -rf "$APP_PATH"
  fvm flutter pub get
  fvm flutter build macos --release
  [ -d "$APP_PATH" ] || fail "built app not found at $APP_PATH"
}

sign() {
  codesign --force --options runtime --timestamp --sign "$IDENTITY" \
    ${KEYCHAIN:+--keychain "$KEYCHAIN"} "$@"
}

# Inside out, one at a time: --deep would give every nested bundle the app's
# entitlements. Each keeps its own instead. Files are signed only when they
# are programs; the bundled hook scripts are plain resources.
sign_nested() {
  find "$APP_PATH/Contents/Frameworks" -depth \
      \( -type f -perm +111 -o -name "*.framework" -o -name "*.xpc" -o -name "*.app" \) \
      -print0 \
    | while IFS= read -r -d '' nested; do
        if [ -d "$nested" ] || [[ "$(file -b "$nested")" == *Mach-O* ]]; then
          sign --preserve-metadata=entitlements "$nested"
        fi
      done
}

sign_app() {
  sign_nested
  sign --entitlements "$ENTITLEMENTS" "$APP_PATH"
  codesign --verify --deep --strict --verbose=2 "$APP_PATH"
}

stage_dmg() {
  rm -rf "$DMG_STAGE"
  mkdir -p "$DMG_STAGE"
  cp -R "$APP_PATH" "$DMG_STAGE/"
}

build_dmg() {
  stage_dmg
  # create-dmg adds the Applications link itself; one staged here collides.
  # What a failed run leaves behind is thrown away, not shipped. It lays the
  # window out through Finder, which an agent with no one logged in lacks.
  if on_agent || ! command -v create-dmg >/dev/null 2>&1 \
    || ! create-dmg --volname Iris --window-pos 200 120 --window-size 600 400 \
      --icon-size 100 --app-drop-link 450 185 "$DMG_DRAFT" "$DMG_STAGE/"; then
    rm -f "$DMG_DRAFT"
    ln -sfn /Applications "$DMG_STAGE/Applications"
    hdiutil create -volname Iris -srcfolder "$DMG_STAGE" -ov -format UDZO "$DMG_DRAFT"
  fi
  rm -rf "$DMG_STAGE"
  codesign --force --timestamp --sign "$IDENTITY" \
    ${KEYCHAIN:+--keychain "$KEYCHAIN"} "$DMG_DRAFT"
}

# Runs a notarytool subcommand with the credentials.
notary() {
  xcrun notarytool "$@" "${NOTARY_AUTH[@]}"
}

# A field of notarytool's JSON answer; empty when it is not there.
answer_field() {
  plutil -extract "$2" raw -o - - <<<"$1" 2>/dev/null || true
}

notarize() {
  local answer status
  answer="$(notary submit "$DMG_DRAFT" --wait --timeout 30m --output-format json)" || true
  status="$(answer_field "$answer" status)"
  if [ "$status" != "Accepted" ]; then
    echo "$answer" >&2
    local id
    id="$(answer_field "$answer" id)"
    [ -z "$id" ] || notary log "$id" >&2
    fail "Apple did not accept the DMG (status: ${status:-none})"
  fi
  xcrun stapler staple "$DMG_DRAFT"
  xcrun stapler validate "$DMG_DRAFT"
  mv "$DMG_DRAFT" "$DMG_PATH"
}

# Taken before the build, which may itself rewrite tracked files.
source_commit() {
  local commit
  commit="$(git rev-parse HEAD 2>/dev/null)" || commit="unknown"
  [ -z "$(git status --porcelain --untracked-files=no 2>/dev/null)" ] || commit="$commit-dirty"
  echo "$commit"
}

main() {
  [ $# -eq 0 ] || fail "unknown argument '$1'"
  cd "$(dirname "$0")/.."
  [ -f pubspec.yaml ] || fail "no pubspec.yaml here; run the script from the repository"
  # First, so no failure leaves an earlier run's DMG to be taken for this one.
  mkdir -p "$OUTPUT_DIR"
  rm -f "$DMG_PATH" "$DMG_DRAFT" "$DMG_PATH.commit"
  command -v pod >/dev/null 2>&1 || fail "CocoaPods (pod) is not on the PATH"
  local source
  source="$(source_commit)"
  if on_agent; then
    resolve_agent_credentials
  else
    resolve_vault_credentials
  fi
  resolve_identity
  build_app
  sign_app
  build_dmg
  notarize
  echo "$source" > "$DMG_PATH.commit"
  echo "==> Signed and notarized: $DMG_PATH"
}

main "$@"
