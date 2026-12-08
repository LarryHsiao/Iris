#!/usr/bin/env bash
#
# Tests for publish_macos.sh: both ways of getting credentials, run with every
# outside tool replaced by a stub that records how it was called. Nothing is
# built, signed or sent to Apple. macOS only (the script uses plutil).
set -uo pipefail

readonly SCRIPT="$(cd "$(dirname "$0")" && pwd)/publish_macos.sh"
failures=0
boxes=()
trap 'rm -rf ${boxes[@]+"${boxes[@]}"}' EXIT

stub() {
  printf '#!/usr/bin/env bash\necho "%s $*" >> "$CALLS"\n%s\n' "$1" "$2" > "$bin/$1"
  chmod +x "$bin/$1"
}

# A throwaway repository, home and tool folder for one case.
sandbox() {
  box="$(mktemp -d)"
  boxes+=("$box")
  bin="$box/bin"
  export CALLS="$box/calls"
  mkdir -p "$bin" "$box/repo/scripts" "$box/repo/macos/Runner" "$box/home/.claude/hooks"
  cp "$SCRIPT" "$box/repo/scripts/"
  touch "$box/repo/pubspec.yaml" "$box/repo/macos/Runner/Release.entitlements" "$CALLS"
  printf '#!/usr/bin/env bash\necho "secret.sh $*" >> "$CALLS"\necho value\n' \
    > "$box/home/.claude/hooks/secret.sh"
  chmod +x "$box/home/.claude/hooks/secret.sh"
  stub fvm '[ "$2" = build ] && mkdir -p build/macos/Build/Products/Release/Iris.app/Contents/Frameworks; true'
  stub security 'case "$1" in
    find-identity) echo "  1) ABC123 \"Developer ID Application: Someone (2SX9WGZ5F8)\"" ;;
    list-keychains) [ "$#" -eq 3 ] && [ -z "${EMPTY_KEYCHAINS:-}" ] && echo "    \"/Users/x/login.keychain-db\"" ;;
  esac; true'
  stub codesign 'true'
  stub pod 'true'
  stub git 'case "$1" in rev-parse) echo abc123 ;; status) printf "%s" "${DIRTY:-}" ;; esac'
  stub create-dmg 'for a in "$@"; do case "$a" in *.dmg) : > "$a" ;; esac; done'
  stub hdiutil 'for a in "$@"; do case "$a" in *.dmg) : > "$a" ;; esac; done'
  stub xcrun '[ "$2" = submit ] && echo "{\"id\":\"s-1\",\"status\":\"${NOTARY_STATUS:-Accepted}\"}"; true'
}

# Runs the script in the sandbox with only the given variables set.
run() {
  env -i PATH="$bin:/usr/bin:/bin" HOME="$box/home" CALLS="$CALLS" "$@" \
    bash "$box/repo/scripts/publish_macos.sh" > "$box/out" 2>&1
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
dmg() { [ -f "$box/repo/build/publish/flutter/Iris.dmg" ]; }

ci_env=(
  DEVELOPER_ID_CERT_BASE64=Y2VydA== DEVELOPER_ID_CERT_PASSWORD=p
  NOTARY_API_KEY_BASE64=a2V5 NOTARY_API_KEY_ID=KID KEYCHAIN_PASSWORD=k
)

sandbox; run
check "local: produces the DMG" '[ $status -eq 0 ] && dmg'
check "local: notarizes with the Apple ID" 'called "notarytool submit.*--apple-id value"'
check "local: makes no keychain" '! called "security create-keychain"'

sandbox; run "${ci_env[@]}"
check "agent: produces the DMG" '[ $status -eq 0 ] && dmg'
check "agent: notarizes with the API key" 'called "notarytool submit.*--key-id KID" && ! called "--apple-id"'
check "agent: never asks the vault" '! called "secret.sh"'
check "agent: signs from its own keychain" 'called "codesign.*--keychain .*build.keychain-db"'
check "agent: removes its keychain" 'called "security delete-keychain"'
check "agent: restores the keychain list" 'tail -n 3 "$CALLS" | grep -q "list-keychains -d user -s /Users/x/login.keychain-db"'

check "agent: builds the DMG without Finder" 'called "hdiutil create" && ! called "^create-dmg"'

sandbox; run "${ci_env[@]}" EMPTY_KEYCHAINS=1
check "agent: stops when the keychain list reads empty" '[ $status -ne 0 ] && ! called "list-keychains -d user -s"'

sandbox; run "${ci_env[@]}" NOTARY_API_ISSUER_ID=not-a-uuid
check "agent: leaves out an issuer that is no UUID" '! called "--issuer"'
check "agent: says it left the issuer out" 'grep -q "NOTARY_API_ISSUER_ID is not a UUID" "$box/out"'

sandbox; run "${ci_env[@]}" NOTARY_API_ISSUER_ID=12345678-1234-1234-1234-123456789012
check "agent: passes a UUID issuer" 'called "--issuer 12345678-1234"'

sandbox; run DEVELOPER_ID_CERT_BASE64=Y2VydA==
check "agent: a missing variable fails before the build" '[ $status -ne 0 ] && ! called "fvm"'

sandbox; run "${ci_env[@]}" NOTARY_STATUS=Invalid
check "rejected: fails and leaves no DMG" '[ $status -ne 0 ] && ! dmg'
check "rejected: asks Apple for the log" 'called "notarytool log s-1"'
check "rejected: still removes the keychain" 'called "security delete-keychain"'

sandbox; run
check "records the commit it built" '[ "$(cat "$box/repo/build/publish/flutter/Iris.dmg.commit")" = abc123 ]'
sandbox; run DIRTY=" M lib/main.dart"
check "marks a build with uncommitted changes" '[ "$(cat "$box/repo/build/publish/flutter/Iris.dmg.commit")" = abc123-dirty ]'

sandbox; rm "$bin/pod"; run "${ci_env[@]}"
check "no CocoaPods: fails before any keychain or build" '[ $status -ne 0 ] && ! called "fvm" && ! called "security create-keychain" && grep -q "CocoaPods" "$box/out"'

echo
[ "$failures" -eq 0 ] && echo "all passed" || echo "$failures failed"
exit "$failures"
