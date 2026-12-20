#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

TEMP_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/lyromorph-notarization-test.XXXXXX")"
trap 'rm -rf "$TEMP_ROOT"' EXIT
MOCK_BIN="$TEMP_ROOT/bin"
export CALL_LOG="$TEMP_ROOT/calls.log"
OUTPUT_DIR="$TEMP_ROOT/output"
mkdir -p "$MOCK_BIN" "$OUTPUT_DIR"
: > "$CALL_LOG"
export FIXTURE_BIN_DIR="$TEMP_ROOT/alternate-bin"
mkdir -p "$FIXTURE_BIN_DIR/LyromorphVisuals_LyromorphVisuals.bundle/Shaders"
cat > "$FIXTURE_BIN_DIR/Lyromorph" <<'EOF'
#!/bin/zsh
exit 0
EOF
chmod +x "$FIXTURE_BIN_DIR/Lyromorph"
touch "$FIXTURE_BIN_DIR/LyromorphVisuals_LyromorphVisuals.bundle/Shaders/EdgeGlow.metal"

cat > "$MOCK_BIN/swift" <<'EOF'
#!/bin/zsh
print -r -- "$0:t $*" >> "$CALL_LOG"
if [[ "$*" == *"--show-bin-path"* ]]; then
    print -r -- "$FIXTURE_BIN_DIR"
fi
EOF
chmod +x "$MOCK_BIN/swift"

for tool in codesign xcrun spctl; do
    cat > "$MOCK_BIN/$tool" <<'EOF'
#!/bin/zsh
print -r -- "$0:t $*" >> "$CALL_LOG"
EOF
    chmod +x "$MOCK_BIN/$tool"
done

cat > "$MOCK_BIN/hdiutil" <<'EOF'
#!/bin/zsh
print -r -- "hdiutil $*" >> "$CALL_LOG"
case "$1" in
    create)
        for argument in "$@"; do output="$argument"; done
        : > "$output"
        ;;
    attach)
        arguments=("$@")
        for ((index = 1; index <= $#; index++)); do
            if [[ "${arguments[index]}" == "-mountpoint" ]]; then
                ((next = index + 1))
                mountpoint="${arguments[next]}"
            fi
        done
        mkdir -p "$mountpoint/Lyromorph.app"
        ;;
    detach)
        rm -rf "$2/Lyromorph.app"
        ;;
esac
EOF
chmod +x "$MOCK_BIN/hdiutil"

cat > "$MOCK_BIN/diskutil" <<'EOF'
#!/bin/zsh
print -r -- "$0:t $*" >> "$CALL_LOG"
if [[ "${DISKUTIL_FAIL:-0}" == "1" ]]; then exit 1; fi
if [[ "$1" == "image" && "$2" == "create" && "$3" == "from" ]]; then
    for argument in "$@"; do output="$argument"; done
    : > "$output"
fi
EOF
chmod +x "$MOCK_BIN/diskutil"

PATH="$MOCK_BIN:$PATH" \
OUTPUT_DIR="$OUTPUT_DIR" \
SIGN_IDENTITY="Developer ID Application: Test" \
NOTARYTOOL_PROFILE="test-profile" \
NOTARYTOOL_KEYCHAIN="/tmp/ci.keychain-db" \
APP_VERSION="1.2.3" \
NOTARIZE=1 \
Scripts/package-app.sh > /dev/null

cmp "$FIXTURE_BIN_DIR/Lyromorph" "$OUTPUT_DIR/Lyromorph.app/Contents/MacOS/Lyromorph"
grep -F -- "--timestamp" "$CALL_LOG" > /dev/null
grep -F -- "--keychain /tmp/ci.keychain-db" "$CALL_LOG" > /dev/null
test "$(plutil -extract CFBundleShortVersionString raw "$OUTPUT_DIR/Lyromorph.app/Contents/Info.plist")" = "1.2.3"
grep -F "diskutil image create from --format UDZO $OUTPUT_DIR/Lyromorph" "$CALL_LOG" > /dev/null
grep -F "xcrun stapler validate $OUTPUT_DIR/Lyromorph.dmg" "$CALL_LOG" > /dev/null
grep -F "spctl -a -t open --context context:primary-signature -vv $OUTPUT_DIR/Lyromorph.dmg" "$CALL_LOG" > /dev/null
awk -v prefix="spctl -a -t execute -vv $OUTPUT_DIR/" -v suffix="/Lyromorph.app" '
    index($0, prefix) == 1 && substr($0, length($0) - length(suffix) + 1) == suffix { found = 1 }
    END { exit(found ? 0 : 1) }
' "$CALL_LOG"
if grep -F "spctl -a -vv $OUTPUT_DIR/Lyromorph.app" "$CALL_LOG" > /dev/null; then
    print "Original app must not be the final Gatekeeper assessment target" >&2
    exit 1
fi

export DISKUTIL_FAIL=1
PATH="$MOCK_BIN:$PATH" \
OUTPUT_DIR="$OUTPUT_DIR" \
SIGN_IDENTITY="Developer ID Application: Test" \
NOTARYTOOL_PROFILE="test-profile" \
NOTARIZE=1 \
Scripts/package-app.sh > /dev/null
grep -F "hdiutil create -volname Lyromorph -srcfolder $OUTPUT_DIR/Lyromorph -ov -format UDZO $OUTPUT_DIR/Lyromorph.dmg" "$CALL_LOG" > /dev/null

print "Notarization command flow passed"
