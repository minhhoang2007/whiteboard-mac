#!/bin/bash
set -e
cd "$(dirname "$0")"

if ! command -v swiftc >/dev/null 2>&1; then
  echo "swiftc not found. Install Xcode or run: xcode-select --install"
  exit 1
fi

APP="build/Whiteboard.app"
rm -rf build
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp macos/Info.plist "$APP/Contents/"
cp macos/AppIcon.icns "$APP/Contents/Resources/"
rsync -a --exclude .DS_Store web/ "$APP/Contents/Resources/web/"
if [ -n "$WHITEBOARD_GOOGLE_CLIENT_ID" ]; then
  printf '{"client_id": "%s", "client_secret": "%s"}\n' "$WHITEBOARD_GOOGLE_CLIENT_ID" "$WHITEBOARD_GOOGLE_CLIENT_SECRET" \
    > "$APP/Contents/Resources/google.json"
elif [ -f macos/google.json ]; then
  cp macos/google.json "$APP/Contents/Resources/google.json"
else
  echo "Note: no Google client ID, so this build has no Google sign-in."
fi

echo "Compiling..."
BIN="$APP/Contents/MacOS/Whiteboard"
if [ "$1" = "--dist" ]; then
  swiftc -O -target arm64-apple-macos11 macos/*.swift -o build/whiteboard-arm64
  swiftc -O -target x86_64-apple-macos11 macos/*.swift -o build/whiteboard-x86_64
  lipo -create build/whiteboard-arm64 build/whiteboard-x86_64 -output "$BIN"
  rm build/whiteboard-arm64 build/whiteboard-x86_64
else
  swiftc -O macos/*.swift -o "$BIN"
fi
codesign --force --deep --sign - "$APP" >/dev/null 2>&1 || true

if [ "$1" = "--dist" ]; then
  mkdir -p build/dmg
  cp -R "$APP" build/dmg/
  ln -s /Applications build/dmg/Applications
  hdiutil create -volname Whiteboard -srcfolder build/dmg -ov -format UDZO build/Whiteboard.dmg >/dev/null
  rm -rf build/dmg
  echo "Done: build/Whiteboard.dmg"
  exit 0
fi

echo "Installing to /Applications..."
osascript -e 'tell application id "local.whiteboard.app" to quit' >/dev/null 2>&1 || true
sleep 1
rm -rf /Applications/Whiteboard.app
cp -R "$APP" /Applications/
xattr -dr com.apple.quarantine /Applications/Whiteboard.app 2>/dev/null || true
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f /Applications/Whiteboard.app >/dev/null 2>&1 || true
echo "Done."
open /Applications/Whiteboard.app
