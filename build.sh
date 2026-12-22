#!/bin/bash
# Compila «Chats Flotante.app» en esta carpeta. No instala nada.
set -e
cd "$(dirname "$0")"
APP="Chats Flotante.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -O main.swift -o "$APP/Contents/MacOS/chats-flotante"
cp vista.html uso.py "$APP/Contents/Resources/"
cat > "$APP/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>io.github.joel-tovar.chats-flotante</string>
<key>CFBundleName</key><string>Chats Flotante</string>
<key>CFBundleExecutable</key><string>chats-flotante</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
P
codesign --force --sign - "$APP"
echo "Lista: $PWD/$APP"
