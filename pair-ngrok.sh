#!/usr/bin/env bash
# Re-pair or change ngrok domain only (server already installed)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LA_NGROK_LABEL="com.claudedesktop.shortcut.ngrok"
PLIST_NGROK="$HOME/Library/LaunchAgents/${LA_NGROK_LABEL}.plist"
LOG_NGROK="$SCRIPT_DIR/launchd-ngrok.log"

CONFIG_JSON="$SCRIPT_DIR/config.json"
if [[ ! -f "$CONFIG_JSON" ]]; then
  echo "Missing config.json — run ./install.sh first."
  exit 1
fi
PORT="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["port"])' "$CONFIG_JSON")"

echo "Reserved domain dashboard: https://dashboard.ngrok.com/domains"
command -v open &>/dev/null && open "https://dashboard.ngrok.com/domains"
read -r -p "Paste domain (hostname only): " RAW_DOMAIN
DOMAIN="${RAW_DOMAIN#https://}"; DOMAIN="${DOMAIN#http://}"; DOMAIN="${DOMAIN%%/*}"
[[ -n "$DOMAIN" ]] || { echo "Empty domain."; exit 1; }

NGROK_BIN="$(command -v ngrok)"
cat > "$PLIST_NGROK" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key><string>${LA_NGROK_LABEL}</string>
    <key>ProgramArguments</key>
    <array>
        <string>${NGROK_BIN}</string>
        <string>http</string>
        <string>${PORT}</string>
        <string>--url</string>
        <string>https://${DOMAIN}</string>
    </array>
    <key>RunAtLoad</key><true/>
    <key>KeepAlive</key><true/>
    <key>StandardOutPath</key><string>${LOG_NGROK}</string>
    <key>StandardErrorPath</key><string>${LOG_NGROK}</string>
</dict>
</plist>
EOF

launchctl unload "$PLIST_NGROK" 2>/dev/null || true
launchctl load "$PLIST_NGROK"
echo "OK — https://${DOMAIN}/open-claude"
