#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
XCODEGEN="${XCODEGEN:-}"
if [[ -z "$XCODEGEN" ]]; then
    if command -v xcodegen > /dev/null 2>&1; then
        XCODEGEN="$(command -v xcodegen)"
    elif [[ -x "$ROOT/.tools/bin/xcodegen" ]]; then
        XCODEGEN="$ROOT/.tools/bin/xcodegen"
    else
        print "xcodegen is required on PATH or at .tools/bin/xcodegen" >&2
        exit 2
    fi
fi

mkdir -p "$ROOT/.tools"
TEMP_DIR="$(mktemp -d "$ROOT/.tools/xcode-project.XXXXXX")"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
cleanup() {
    local app_path="$TEMP_DIR/DerivedData/Build/Products/Release/Lyromorph.app"
    if [[ -d "$app_path" && -x "$LSREGISTER" ]]; then
        "$LSREGISTER" -u "$app_path" >/dev/null 2>&1 || true
    fi
    rm -rf -- "$TEMP_DIR"
}
trap cleanup EXIT

cd "$ROOT"
"$XCODEGEN" generate --spec "$ROOT/project.yml" --project "$TEMP_DIR"
ln -s "$ROOT/App" "$TEMP_DIR/App"

signing_args=()
if [[ -n "${DEVELOPMENT_TEAM:-}" ]]; then
    signing_args+=("DEVELOPMENT_TEAM=$DEVELOPMENT_TEAM")
else
    signing_args+=("CODE_SIGNING_ALLOWED=NO")
fi

xcodebuild \
    -project "$TEMP_DIR/Lyromorph.xcodeproj" \
    -scheme Lyromorph \
    -configuration Release \
    -destination 'platform=macOS,arch=arm64' \
    -derivedDataPath "$TEMP_DIR/DerivedData" \
    build "${signing_args[@]}"
