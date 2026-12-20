#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

CONFIGURATION=${CONFIGURATION:-Release}
OUTPUT_DIR=${OUTPUT_DIR:-$ROOT/build}
SIGN_IDENTITY=${SIGN_IDENTITY:--}
NOTARIZE=${NOTARIZE:-0}
NOTARYTOOL_PROFILE=${NOTARYTOOL_PROFILE:-}
NOTARYTOOL_KEYCHAIN=${NOTARYTOOL_KEYCHAIN:-}
APP_VERSION=${APP_VERSION:-1.0.0}
BUILD_NUMBER=${BUILD_NUMBER:-1}
CREATE_DMG=${CREATE_DMG:-1}

APP="$OUTPUT_DIR/Lyromorph.app"
DMG="$OUTPUT_DIR/Lyromorph.dmg"
CONTENTS="$APP/Contents"
EXECUTABLE="$CONTENTS/MacOS/Lyromorph"
RESOURCES="$CONTENTS/Resources"

if [[ "$CONFIGURATION" != "Debug" && "$CONFIGURATION" != "Release" ]]; then
    print "CONFIGURATION must be Debug or Release" >&2
    exit 2
fi

BUILD_CONFIGURATION=$(print "$CONFIGURATION" | tr '[:upper:]' '[:lower:]')
swift build -c "$BUILD_CONFIGURATION"
BIN_DIR="$(swift build -c "$BUILD_CONFIGURATION" --show-bin-path)"
if [[ ! -f App/Resources/AppIcon.png ]]; then
    swift Scripts/generate-icon.swift
fi

mkdir -p "$OUTPUT_DIR"
rm -rf "$APP" "$DMG"
mkdir -p "$CONTENTS/MacOS" "$RESOURCES"
cp "$BIN_DIR/Lyromorph" "$EXECUTABLE"
cp App/Info.plist "$CONTENTS/Info.plist"
cp App/Resources/AppIcon.png "$RESOURCES/AppIcon.png"
cp App/Resources/LICENSE.txt "$RESOURCES/LICENSE.txt"
ditto "$BIN_DIR/LyromorphVisuals_LyromorphVisuals.bundle" "$RESOURCES/LyromorphVisuals_LyromorphVisuals.bundle"
if [[ -d "$BIN_DIR/Lyromorph_Lyromorph.bundle" ]]; then
    ditto "$BIN_DIR/Lyromorph_Lyromorph.bundle" "$RESOURCES/Lyromorph_Lyromorph.bundle"
fi

plutil -replace CFBundleExecutable -string Lyromorph "$CONTENTS/Info.plist"
plutil -replace CFBundleIdentifier -string com.lyromorph.music "$CONTENTS/Info.plist"
plutil -replace CFBundleName -string Lyromorph "$CONTENTS/Info.plist"
plutil -replace CFBundleShortVersionString -string "$APP_VERSION" "$CONTENTS/Info.plist"
plutil -replace CFBundleVersion -string "$BUILD_NUMBER" "$CONTENTS/Info.plist"
plutil -replace LSMinimumSystemVersion -string 15.0 "$CONTENTS/Info.plist"
plutil -lint "$CONTENTS/Info.plist"

test -x "$EXECUTABLE"
test -s "$RESOURCES/AppIcon.png"
test -s "$RESOURCES/LICENSE.txt"
test -d "$RESOURCES/LyromorphVisuals_LyromorphVisuals.bundle"

codesign_args=(--force --sign "$SIGN_IDENTITY" --options runtime --entitlements App/Lyromorph.entitlements)
if [[ "$SIGN_IDENTITY" != "-" ]]; then
    codesign_args+=(--timestamp)
fi
codesign "${codesign_args[@]}" "$APP"
codesign --verify --deep --strict --verbose=2 "$APP"

if [[ "$CREATE_DMG" == "1" ]]; then
    STAGING="$OUTPUT_DIR/Lyromorph"
    rm -rf "$STAGING"
    mkdir -p "$STAGING"
    ditto "$APP" "$STAGING/Lyromorph.app"
    ln -s /Applications "$STAGING/Applications"
    if ! diskutil image create from --format UDZO "$STAGING" "$DMG"; then
        hdiutil create -volname Lyromorph -srcfolder "$STAGING" -ov -format UDZO "$DMG"
    fi
    rm -rf "$STAGING"
fi

if [[ "$NOTARIZE" == "1" ]]; then
    if [[ "$SIGN_IDENTITY" == "-" ]]; then
        print "NOTARIZE=1 requires a Developer ID Application identity in SIGN_IDENTITY" >&2
        exit 2
    fi
    if [[ -z "$NOTARYTOOL_PROFILE" ]]; then
        print "NOTARIZE=1 requires NOTARYTOOL_PROFILE" >&2
        exit 2
    fi
    if [[ "$CREATE_DMG" != "1" ]]; then
        print "NOTARIZE=1 requires CREATE_DMG=1" >&2
        exit 2
    fi
    notary_args=(submit "$DMG" --keychain-profile "$NOTARYTOOL_PROFILE" --wait)
    if [[ -n "$NOTARYTOOL_KEYCHAIN" ]]; then
        notary_args+=(--keychain "$NOTARYTOOL_KEYCHAIN")
    fi
    xcrun notarytool "${notary_args[@]}"
    xcrun stapler staple "$DMG"
    xcrun stapler validate "$DMG"
    spctl -a -t open --context context:primary-signature -vv "$DMG"

    MOUNT_DIR="$(mktemp -d "$OUTPUT_DIR/notarized.XXXXXX")"
    cleanup_notarized_mount() {
        hdiutil detach "$MOUNT_DIR" -quiet > /dev/null 2>&1 || true
        rmdir "$MOUNT_DIR" 2> /dev/null || true
    }
    trap cleanup_notarized_mount EXIT
    hdiutil attach "$DMG" -nobrowse -readonly -mountpoint "$MOUNT_DIR" > /dev/null
    spctl -a -t execute -vv "$MOUNT_DIR/Lyromorph.app"
    cleanup_notarized_mount
    trap - EXIT
fi

print "$APP"
if [[ "$CREATE_DMG" == "1" ]]; then
    print "$DMG"
fi
