#!/bin/sh
# ビルドして ~/Applications/netdot.app に入れて起動する
set -e
cd "$(dirname "$0")"
APP=build/netdot.app
rm -rf build && mkdir -p "$APP/Contents/MacOS"
swiftc -O -o "$APP/Contents/MacOS/netdot" main.swift
cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.netdot</string>
<key>CFBundleName</key><string>netdot</string>
<key>CFBundleExecutable</key><string>netdot</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>LSUIElement</key><true/>
<key>LSMinimumSystemVersion</key><string>13.0</string>
</dict></plist>
EOF
codesign --force -s - "$APP"
pkill -x netdot 2>/dev/null || true
mkdir -p ~/Applications
rm -rf ~/Applications/netdot.app && cp -R "$APP" ~/Applications/
open ~/Applications/netdot.app
echo "installed: ~/Applications/netdot.app"
