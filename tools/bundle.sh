#!/bin/zsh
# Сборка Qorsar.app, подпись и установка в /Applications.
#   tools/bundle.sh          — собрать, установить и запустить
#   tools/bundle.sh --no-run — без запуска
#   tools/bundle.sh --release — универсальная сборка (Apple Silicon + Intel) и zip для GitHub-релиза, без установки
set -euo pipefail

ROOT=${0:A:h:h}
APP_ID=app.qorsar.notes
VERSION=0.2.0
DEST=/Applications/Qorsar.app
BUILD="$ROOT/build/Qorsar.app"

RELEASE=0
[[ " $* " == *" --release "* ]] && RELEASE=1
ARCHS=()
(( RELEASE )) && ARCHS=(--arch arm64 --arch x86_64)

echo "→ release-сборка${ARCHS:+ (универсальная)}"
(cd "$ROOT" && swift build -c release $ARCHS)
BIN=$(cd "$ROOT" && swift build -c release $ARCHS --show-bin-path)/Qorsar

echo "→ упаковка"
rm -rf "$BUILD"
mkdir -p "$BUILD/Contents/MacOS" "$BUILD/Contents/Resources"
cp "$BIN" "$BUILD/Contents/MacOS/Qorsar"
cp "$ROOT/Resources/AppIcon.icns" "$BUILD/Contents/Resources/AppIcon.icns"
cat > "$BUILD/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Qorsar</string>
  <key>CFBundleDisplayName</key><string>Qorsar</string>
  <key>CFBundleIdentifier</key><string>$APP_ID</string>
  <key>CFBundleExecutable</key><string>Qorsar</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST

# постоянный самоподписанный сертификат, если есть — иначе ad-hoc
IDENTITY=$(security find-identity -p codesigning | awk -F'"' '/"Local Code Signing"/ {print $2; exit}')
if [[ -n $IDENTITY ]]; then
  echo "→ подпись: $IDENTITY"
  codesign --force --options runtime --sign "$IDENTITY" "$BUILD"
else
  echo "→ ad-hoc подпись"
  codesign --force --sign - "$BUILD"
fi

if (( RELEASE )); then
  ZIP="$ROOT/build/Qorsar-$VERSION.zip"
  rm -f "$ZIP"
  ditto -c -k --norsrc --noextattr --keepParent "$BUILD" "$ZIP"
  echo "готово: $ZIP"
  exit 0
fi

echo "→ установка в $DEST"
pkill -x Qorsar 2>/dev/null || true
rm -rf "$DEST"
cp -R "$BUILD" "$DEST"

if [[ " $* " != *" --no-run "* ]]; then
  open "$DEST"
fi
echo "готово: $DEST ($VERSION)"
