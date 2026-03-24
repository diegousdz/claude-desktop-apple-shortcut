#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LA_SERVER_LABEL="com.claudedesktop.shortcut.server"
LA_NGROK_LABEL="com.claudedesktop.shortcut.ngrok"
PLIST_SERVER="$HOME/Library/LaunchAgents/${LA_SERVER_LABEL}.plist"
PLIST_NGROK="$HOME/Library/LaunchAgents/${LA_NGROK_LABEL}.plist"

launchctl unload "$PLIST_NGROK" 2>/dev/null || true
launchctl unload "$PLIST_SERVER" 2>/dev/null || true
rm -f "$PLIST_NGROK" "$PLIST_SERVER"
echo "LaunchAgents removed. You may delete config.json and this folder if you want."
