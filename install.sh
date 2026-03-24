#!/usr/bin/env bash
# Interactive setup: local server + LaunchAgents + ngrok static URL → Apple Shortcuts / Watch
set -euo pipefail

GREEN='\033[0;32m'; CYAN='\033[0;36m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; BOLD='\033[1m'; NC='\033[0m'
info()  { echo -e "${GREEN}[✓]${NC} $*"; }
step()  { echo -e "\n${CYAN}${BOLD}$*${NC}\n"; }
warn()  { echo -e "${YELLOW}[!]${NC} $*"; }
die()   { echo -e "${RED}[×]${NC} $*"; exit 1; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

LA_SERVER_LABEL="com.claudedesktop.shortcut.server"
LA_NGROK_LABEL="com.claudedesktop.shortcut.ngrok"
PLIST_SERVER="$HOME/Library/LaunchAgents/${LA_SERVER_LABEL}.plist"
PLIST_NGROK="$HOME/Library/LaunchAgents/${LA_NGROK_LABEL}.plist"
LOG_SERVER="$SCRIPT_DIR/launchd-server.log"
LOG_NGROK="$SCRIPT_DIR/launchd-ngrok.log"

clear 2>/dev/null || true
echo ""
echo -e "${BOLD}ClaudeDesktopAppleWatchShortcut — installer${NC}"
echo "=================================================="
echo ""

step "Step 1 — Keep this folder in a stable location"
echo "LaunchAgents will point at files in this directory. After install, do not delete or move the folder"
echo "without running uninstall.sh first."
echo ""
echo -e "This project directory is:\n  ${BOLD}$SCRIPT_DIR${NC}"
echo ""
read -r -p "Is this the final location? [Y/n] " OK_LOC
OK_LOC=${OK_LOC:-Y}
if [[ ! "$OK_LOC" =~ ^[Yy] ]]; then
  die "Move the folder where you want it, cd into it, and run: ./install.sh"
fi

step "Step 2 — Path to Claude.app on this Mac"
echo "Tip: In Finder, drag Claude.app into Terminal after the prompt (or paste the path)."
echo "Default for standard installs: /Applications/Claude.app"
echo ""
read -r -p "Full path to Claude.app [/Applications/Claude.app]: " APP_PATH
APP_PATH=${APP_PATH:-/Applications/Claude.app}
# Trim surrounding quotes (Finder paste)
APP_PATH="${APP_PATH%\"}"
APP_PATH="${APP_PATH#\"}"
APP_PATH="${APP_PATH%/}"
if [[ ! -d "$APP_PATH" ]]; then
  die "Not found: $APP_PATH — fix the path and run ./install.sh again."
fi
if [[ "$APP_PATH" != *.app ]]; then
  warn "Path should usually end in .app — continuing anyway."
fi

step "Step 3 — Process name (for launch verification)"
echo "Almost always: Claude (as shown in Activity Monitor for the running app)."
echo ""
read -r -p "Process name [Claude]: " PROC_NAME
PROC_NAME=${PROC_NAME:-Claude}

step "Step 4 — Local HTTP port"
echo "Must match what ngrok forwards. Default 8765."
echo ""
read -r -p "Port [8765]: " PORT
PORT=${PORT:-8765}
if ! [[ "$PORT" =~ ^[0-9]+$ ]] || [[ "$PORT" -lt 1024 || "$PORT" -gt 65535 ]]; then
  die "Invalid port."
fi

info "Writing config.json …"
python3 - "$PORT" "$APP_PATH" "$PROC_NAME" << 'PY'
import json, sys
port, path, proc = sys.argv[1], sys.argv[2], sys.argv[3]
cfg = {"port": int(port), "claude_app_path": path, "process_name": proc}
with open("config.json", "w", encoding="utf-8") as f:
    json.dump(cfg, f, indent=2)
    f.write("\n")
PY

chmod +x "$SCRIPT_DIR/claude_trigger_server.py" 2>/dev/null || true

step "Step 5 — Install local server (LaunchAgent)"
mkdir -p "$HOME/Library/LaunchAgents"
cat > "$PLIST_SERVER" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key><string>${LA_SERVER_LABEL}</string>
    <key>ProgramArguments</key>
    <array>
        <string>/usr/bin/python3</string>
        <string>${SCRIPT_DIR}/claude_trigger_server.py</string>
    </array>
    <key>RunAtLoad</key><true/>
    <key>KeepAlive</key><true/>
    <key>StandardOutPath</key><string>${LOG_SERVER}</string>
    <key>StandardErrorPath</key><string>${LOG_SERVER}</string>
</dict>
</plist>
EOF

launchctl unload "$PLIST_SERVER" 2>/dev/null || true
launchctl load "$PLIST_SERVER"
info "Server LaunchAgent loaded (${LA_SERVER_LABEL})."
sleep 2
if curl -sf "http://127.0.0.1:${PORT}/" | grep -qE '"status"|opened successfully'; then
  info "Local server responds on http://127.0.0.1:${PORT}"
else
  warn "Server may still be starting — check ${SCRIPT_DIR}/claude-trigger-server.log"
fi

step "Step 6 — ngrok CLI"
if ! command -v ngrok &>/dev/null; then
  echo "ngrok is not installed."
  if command -v brew &>/dev/null; then
    read -r -p "Install ngrok with Homebrew now? [Y/n] " DO_BREW
    DO_BREW=${DO_BREW:-Y}
    if [[ "$DO_BREW" =~ ^[Yy] ]]; then
      brew install ngrok/ngrok/ngrok
    else
      die "Install ngrok from https://ngrok.com/download and run ./install.sh again."
    fi
  else
    die "Install Homebrew (https://brew.sh) or ngrok (https://ngrok.com/download), then re-run ./install.sh."
  fi
else
  info "ngrok is already installed."
fi

step "Step 7 — ngrok account: auth token"
echo "Opening the ngrok authtoken page in your browser (sign up / log in if needed) …"
if command -v open &>/dev/null; then open "https://dashboard.ngrok.com/get-started/your-authtoken"; fi
echo ""
echo -e "   ${BOLD}https://dashboard.ngrok.com/get-started/your-authtoken${NC}"
echo ""
echo "Copy your Authtoken."
echo "3) Run this command in this terminal (paste YOUR token):"
echo ""
echo -e "   ${BOLD}ngrok config add-authtoken YOUR_TOKEN_HERE${NC}"
echo ""
read -r -p "Press Enter after you have run ngrok config add-authtoken successfully …"

if ! ngrok config check &>/dev/null; then
  warn "ngrok config check reported an issue — continuing. If the tunnel fails, fix the token and run ./pair-ngrok.sh"
fi

step "Step 8 — ngrok reserved domain (permanent URL)"
echo "Free ngrok accounts include one static dev domain."
echo "Opening Domains in your browser …"
if command -v open &>/dev/null; then open "https://dashboard.ngrok.com/domains"; fi
echo ""
echo -e "   ${BOLD}https://dashboard.ngrok.com/domains${NC}"
echo ""
echo "Create or copy your reserved domain (e.g. something.ngrok-free.app or .ngrok-free.dev)."
echo ""
read -r -p "Paste your domain (hostname only, no https://): " RAW_DOMAIN
[[ -n "$RAW_DOMAIN" ]] || die "Domain required."
DOMAIN="${RAW_DOMAIN#https://}"
DOMAIN="${DOMAIN#http://}"
DOMAIN="${DOMAIN%%/*}"
DOMAIN="${DOMAIN%%\?*}"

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
info "ngrok LaunchAgent loaded (${LA_NGROK_LABEL})."

FINAL_URL="https://${DOMAIN}/open-claude"
FINAL_JSON="${FINAL_URL}?format=json"

step "Step 9 — Test"
echo "Wait a few seconds for ngrok to connect, then:"
echo ""
echo -e "  ${BOLD}Open in a browser:${NC} $FINAL_URL"
echo ""
echo "Claude Desktop should open on this Mac and the page should show success."
echo ""
sleep 4
if curl -sfS "$FINAL_JSON" | grep -q '"status"'; then
  info "Public URL responded OK."
else
  warn "Could not verify yet — try the link manually in a browser."
fi

echo ""
echo -e "${GREEN}${BOLD}Done.${NC}"
echo ""
echo "  Shortcuts / Watch URL:  $FINAL_URL"
echo "  JSON (optional):        $FINAL_JSON"
echo ""
echo "  ── Apple Watch Setup ──────────────────────────────────────"
echo ""
echo "  STEP A — Get the pre-built shortcut"
echo "     1. On your iPhone, open this link:"
echo "        https://www.icloud.com/shortcuts/1060d357f816472095ab08da25e80533"
echo "     2. Tap the blue 'Get Shortcut' button at the bottom."
echo "        A preview sheet opens showing 'Open Claude Desktop'."
echo ""
echo "  STEP B — Enter your ngrok URL inside the shortcut"
echo "     3. In the preview, tap the ... (three dots) in the"
echo "        top-left corner of the red shortcut tile."
echo "        The shortcut editor will open."
echo "     4. Find the 'Text' step with the placeholder URL."
echo "        Replace it with your verified ngrok URL:"
echo "           https://${DOMAIN}"
echo "     5. Tap 'Done' (top-right) to save the shortcut."
echo "     6. Back on the preview sheet, tap 'Add Shortcut'."
echo ""
echo "  STEP C — Assign to Apple Watch Action Button"
echo "     7. On your Apple Watch, open Settings."
echo "     8. Tap 'Action Button'."
echo "     9. Tap 'Action' and choose 'Shortcut'."
echo "    10. Go back, tap 'Shortcut', search for"
echo "        'Open Claude Desktop' and select it."
echo "    11. Exit Settings."
echo ""
echo "  Press the Action Button on your Watch — Claude Desktop opens!"
echo ""
echo "  Logs: $LOG_SERVER | $LOG_NGROK"
echo ""
