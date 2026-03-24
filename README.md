# ClaudeDesktopAppleWatchShortcut

Open **Claude Desktop** on your Mac from your **Apple Watch Action Button** — instantly, from your wrist. Uses a small local Python server + **ngrok** static domain so the URL never changes.

---

## Requirements

- macOS with [Claude Desktop](https://claude.ai/download) installed
- [Homebrew](https://brew.sh) (recommended, for `ngrok`)
- Free [ngrok](https://ngrok.com) account (authtoken + one reserved dev domain)
- iPhone with the **Shortcuts** app
- Apple Watch with an **Action Button** (Ultra / Series 9+)

---

## Quick Start — Run the Installer (on your Mac)

```bash
cd /path/to/ClaudeDesktopAppleWatchShortcut
chmod +x install.sh
./install.sh
```

Follow the prompts to set your Claude.app path, ngrok authtoken, and reserved domain.  
At the end the installer prints your trigger URL: `https://YOUR-DOMAIN.ngrok-free.app/open-claude`

> **✅ That's it for the Mac side.** The installer automatically sets up the server and ngrok as background services that start on every login. Once you've entered your ngrok authtoken and domain, everything runs on its own — no terminal to keep open, no manual steps to repeat. Just press the Action Button on your Apple Watch and Claude Desktop opens.

---

## 📲 Shortcut Setup (from your Mac)

Open this link in your Mac's browser:

> **https://www.icloud.com/shortcuts/1060d357f816472095ab08da25e80533**

Follow the 5 numbered steps below:

---

**① Click "Get Shortcut"** on the iCloud page.

![Step 1 — Click Get Shortcut on your Mac](docs/mac_1_get_shortcut.png)

---

**② Click the `···` (three dots)** in the top-left corner of the red shortcut tile to open the editor.  
*(Step ⑤ — after saving — you'll come back here to click **Add Shortcut**.)*

![Step 2 — Click the three dots on the tile · Step 5 — Click Add Shortcut](docs/mac_2_three_dots.png)

---

**③ Replace the placeholder URL** in the "Text" step with **your ngrok URL** (printed by the installer):
```
https://YOUR-DOMAIN.ngrok-free.app
```
**④ Click "Done"** in the top-right to save, then go back and click **Add Shortcut** (step ⑤).

![Step 3 — Paste your ngrok URL · Step 4 — Click Done](docs/mac_3_editor.png)

---

## ⌚ Apple Watch Setup — Step by Step

### Step 1 — Open Settings → Action Button

On your Apple Watch, open **Settings** and tap **"Action Button"**.

![Step 1 — Tap Action Button in Settings](docs/watch_1_settings.png)

---

### Step 2 — Set Action to Shortcut

Tap the **"Action"** row and select **"Shortcut"** from the list (it gets a blue checkmark ✓).

![Step 2 — Select Shortcut as the Action](docs/watch_2_action_select.png)

---

### Step 3 — Tap the Shortcut Row

Go back. Confirm **Action: Shortcut** is shown, then tap the **"Shortcut"** row below it to choose which shortcut to use.

![Step 3 — Tap the Shortcut row to pick a shortcut](docs/watch_3_shortcut_row.png)

---

### Step 4 — Pick "Open Claude Desktop"

Tap **"Open Claude Desktop"** in the list — it will show a blue checkmark ✓. Exit Settings.

![Step 4 — Select Open Claude Desktop](docs/watch_4_shortcut_select.png)

---

### Step 5 — Press the Action Button!

Press the **orange Action Button** on the side of your Apple Watch.  
You'll see the shortcut launch — and Claude Desktop opens on your Mac.

![Step 5 — Press Action Button → Claude Desktop opens](docs/watch_5_trigger.png)

---

## Files

| File | Purpose |
|------|---------|
| `install.sh` | Full interactive setup |
| `Install.command` | Double-click in Finder (runs `install.sh`) |
| `pair-ngrok.sh` | Change ngrok domain only |
| `uninstall.sh` | Remove LaunchAgents |
| `config.json` | Created by installer (not committed) |
| `claude_trigger_server.py` | HTTP server on `127.0.0.1` |

Logs: `launchd-server.log`, `launchd-ngrok.log` in this directory.


---

> **💡 Note:** You don't have to use your Apple Watch to trigger this. You can also open the **Shortcuts app** on your **iPhone, iPad, or Mac**, find **"Open Claude Desktop"**, and run it manually anytime.
