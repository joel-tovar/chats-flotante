#!/bin/bash
# Compila y deja Chats Flotante arrancando sola al iniciar sesión.
set -e
cd "$(dirname "$0")"
./build.sh
ID=io.github.joel-tovar.chats-flotante; PL="$HOME/Library/LaunchAgents/$ID.plist"
mkdir -p "$HOME/Library/LaunchAgents"
cat > "$PL" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>$ID</string>
<key>ProgramArguments</key><array><string>$PWD/Chats Flotante.app/Contents/MacOS/chats-flotante</string></array>
<key>RunAtLoad</key><true/>
<key>KeepAlive</key><true/>
<key>ProcessType</key><string>Interactive</string>
</dict></plist>
P
launchctl bootout "gui/$(id -u)/$ID" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PL"
echo "Instalada. Abre la app de Claude y mira el borde izquierdo de la pantalla."
