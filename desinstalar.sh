#!/bin/bash
# Apaga Chats Flotante y quita el arranque automático. El conteo queda en ~/.claude/chats-frecuentes (bórralo si quieres).
ID=io.github.joel-tovar.chats-flotante
launchctl bootout "gui/$(id -u)/$ID" 2>/dev/null
rm -f "$HOME/Library/LaunchAgents/$ID.plist"
echo "Desinstalada."
