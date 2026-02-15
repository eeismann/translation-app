#!/bin/bash

ICON_SRC="AppIcon.png"
ICONSET_DIR="AppIcon.iconset"

# Generate High Res Icon
swift GenerateIcon.swift

# Create Iconset Directory
mkdir -p "$ICONSET_DIR"

# Resize images
sips -z 16 16     "$ICON_SRC" --out "$ICONSET_DIR/icon_16x16.png"
sips -z 32 32     "$ICON_SRC" --out "$ICONSET_DIR/icon_16x16@2x.png"
sips -z 32 32     "$ICON_SRC" --out "$ICONSET_DIR/icon_32x32.png"
sips -z 64 64     "$ICON_SRC" --out "$ICONSET_DIR/icon_32x32@2x.png"
sips -z 128 128   "$ICON_SRC" --out "$ICONSET_DIR/icon_128x128.png"
sips -z 256 256   "$ICON_SRC" --out "$ICONSET_DIR/icon_128x128@2x.png"
sips -z 256 256   "$ICON_SRC" --out "$ICONSET_DIR/icon_256x256.png"
sips -z 512 512   "$ICON_SRC" --out "$ICONSET_DIR/icon_256x256@2x.png"
sips -z 512 512   "$ICON_SRC" --out "$ICONSET_DIR/icon_512x512.png"
sips -z 1024 1024 "$ICON_SRC" --out "$ICONSET_DIR/icon_512x512@2x.png"

# Convert to ICNS
iconutil -c icns "$ICONSET_DIR"

# Install to App Bundle
cp AppIcon.icns "TranslationApp.app/Contents/Resources/"

# Update Info.plist
PLIST="TranslationApp.app/Contents/Info.plist"
# Ensure CFBundleIconFile is set
if ! grep -q "CFBundleIconFile" "$PLIST"; then
    # Simple sed insert before the closing </dict>
    sed -i '' '/<\/dict>/i \
    <key>CFBundleIconFile</key>\
    <string>AppIcon</string>\
' "$PLIST"
fi

echo "Icon installed successfully!"
