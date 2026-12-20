#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

for package in LyromorphCore LyromorphMusicBridge LyromorphAudio LyromorphLyrics LyromorphVisuals; do
    swift test --package-path "Packages/$package"
done
swift test
swift build -c release
Scripts/package-app.sh
Scripts/test-notarization-flow.sh

codesign --verify --deep --strict --verbose=2 build/Lyromorph.app
plutil -lint build/Lyromorph.app/Contents/Info.plist
test -s build/Lyromorph.app/Contents/Resources/AppIcon.png
test -s build/Lyromorph.app/Contents/Resources/LICENSE.txt
test -d build/Lyromorph.app/Contents/Resources/LyromorphVisuals_LyromorphVisuals.bundle
test -s build/Lyromorph.dmg
codesign -dv build/Lyromorph.app 2>&1 | grep 'runtime' > /dev/null
hdiutil verify build/Lyromorph.dmg

print "Release verification complete"
