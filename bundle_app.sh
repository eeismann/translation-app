#!/bin/bash

APP_NAME="TranslationApp"
OUTPUT_DIR="."
EXECUTABLE_PATH=".build/release/TranslationApp"

# Ensure release build exists
swift build -c release

# Create App Bundle Structure
APP_BUNDLE="$OUTPUT_DIR/$APP_NAME.app"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

# Copy Executable
cp "$EXECUTABLE_PATH" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

# Create Info.plist
cat > "$APP_BUNDLE/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>$APP_NAME</string>
    <key>CFBundleIdentifier</key>
    <string>com.example.$APP_NAME</string>
    <key>CFBundleName</key>
    <string>$APP_NAME</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSScreenCaptureUsageDescription</key>
    <string>We need access to screen recording to translate text visible on your screen.</string>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
EOF

# Remove extended attributes to prevent security warnings (optional but good practice)
xattr -cr "$APP_BUNDLE"

# Explicitly update the timestamp of the app bundle
touch "$APP_BUNDLE"

# Force ad-hoc code signing to ensure permissions stick
codesign --force --deep --sign - "$APP_BUNDLE"

echo "Successfully created $APP_BUNDLE"
echo "You can now drag $APP_NAME.app to your Applications folder or Desktop."
