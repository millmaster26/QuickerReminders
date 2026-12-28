#!/bin/bash
# Builds "Quicker Reminders.app" into the build folder.
#   ./build.sh           build
#   ./build.sh run       build and open
#   ./build.sh samples   build and open with sample reminders
#   ./build.sh test      run the tests
set -euo pipefail
cd "$(dirname "$0")"

if ! command -v swift >/dev/null; then echo "Install Xcode from the App Store first."; exit 1; fi
if [ "${1:-}" = test ]; then exec swift test; fi

swift build -c release
app="build/Quicker Reminders.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/QuickerReminders" "$app/Contents/MacOS/"
cp Support/Info.plist "$app/Contents/"
cp Support/AppIcon.icns "$app/Contents/Resources/"
codesign --force --sign - "$app"
echo "Built $PWD/$app"

case "${1:-}" in
    run) open -n "$app" ;;
    samples) open -n "$app" --args --samples ;;
esac
