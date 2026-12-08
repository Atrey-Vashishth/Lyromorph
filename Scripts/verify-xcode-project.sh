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
trap 'rm -rf -- "$TEMP_DIR"' EXIT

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
    build "${signing_args[@]}"
