#!/usr/bin/env python3
"""
Local HTTP trigger: opens Claude Desktop when a URL is hit (for Shortcuts / Apple Watch via ngrok).
Configuration: config.json next to this file (created by install.sh).
"""

from http.server import HTTPServer, BaseHTTPRequestHandler
from urllib.parse import urlparse, parse_qs
import json
import logging
import os
import subprocess
import time

_PROJECT_DIR = os.path.dirname(os.path.abspath(__file__))
_CONFIG_PATH = os.path.join(_PROJECT_DIR, "config.json")
_LOG_FILE = os.path.join(_PROJECT_DIR, "claude-trigger-server.log")

TRIGGER_PATHS = frozenset({"/", "/open", "/open-claude"})

HTML_OK = """<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Claude — opened</title>
  <style>
    :root { color-scheme: light dark; }
    body {
      font-family: system-ui, -apple-system, "Segoe UI", sans-serif;
      margin: 0; min-height: 100vh;
      display: flex; align-items: center; justify-content: center;
      background: #f6f6f7;
      color: #111;
    }
    @media (prefers-color-scheme: dark) {
      body { background: #1a1a1c; color: #f0f0f0; }
    }
    .card {
      text-align: center;
      padding: 2rem 2.25rem;
      border-radius: 16px;
      background: #fff;
      box-shadow: 0 8px 32px rgba(0,0,0,.08);
      max-width: 22rem;
    }
    @media (prefers-color-scheme: dark) {
      .card { background: #2c2c2e; box-shadow: 0 8px 32px rgba(0,0,0,.4); }
    }
    .icon { font-size: 2.5rem; line-height: 1; margin-bottom: 0.75rem; }
    h1 { font-size: 1.25rem; font-weight: 600; margin: 0 0 0.5rem; }
    p { margin: 0; font-size: 0.95rem; opacity: 0.85; line-height: 1.45; }
  </style>
</head>
<body>
  <div class="card">
    <div class="icon" aria-hidden="true">✓</div>
    <h1>Claude desktop app opened successfully</h1>
    <p>You can close this tab and use Claude on your Mac.</p>
  </div>
</body>
</html>
"""

HTML_PENDING = """<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Claude — launching</title>
  <style>
    :root { color-scheme: light dark; }
    body {
      font-family: system-ui, -apple-system, "Segoe UI", sans-serif;
      margin: 0; min-height: 100vh;
      display: flex; align-items: center; justify-content: center;
      background: #f6f6f7;
      color: #111;
    }
    @media (prefers-color-scheme: dark) {
      body { background: #1a1a1c; color: #f0f0f0; }
    }
    .card {
      text-align: center;
      padding: 2rem 2.25rem;
      border-radius: 16px;
      background: #fff;
      box-shadow: 0 8px 32px rgba(0,0,0,.08);
      max-width: 22rem;
    }
    @media (prefers-color-scheme: dark) {
      .card { background: #2c2c2e; box-shadow: 0 8px 32px rgba(0,0,0,.4); }
    }
    h1 { font-size: 1.2rem; font-weight: 600; margin: 0 0 0.5rem; }
    p { margin: 0; font-size: 0.95rem; opacity: 0.85; line-height: 1.45; }
  </style>
</head>
<body>
  <div class="card">
    <h1>Claude is launching</h1>
    <p>macOS was asked to open Claude. If nothing appears, check the app path in config.json.</p>
  </div>
</body>
</html>
"""

HTML_ERR = """<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Claude — error</title>
  <style>
    :root { color-scheme: light dark; }
    body {
      font-family: system-ui, -apple-system, "Segoe UI", sans-serif;
      margin: 0; min-height: 100vh;
      display: flex; align-items: center; justify-content: center;
      background: #f6f6f7;
      color: #111;
    }
    @media (prefers-color-scheme: dark) {
      body { background: #1a1a1c; color: #f0f0f0; }
    }
    .card {
      text-align: center;
      padding: 2rem 2.25rem;
      border-radius: 16px;
      background: #fff;
      box-shadow: 0 8px 32px rgba(0,0,0,.08);
      max-width: 24rem;
    }
    @media (prefers-color-scheme: dark) {
      .card { background: #2c2c2e; box-shadow: 0 8px 32px rgba(0,0,0,.4); }
    }
    h1 { font-size: 1.2rem; font-weight: 600; margin: 0 0 0.5rem; color: #c00; }
    @media (prefers-color-scheme: dark) {
      h1 { color: #f66; }
    }
    p { margin: 0; font-size: 0.9rem; opacity: 0.85; line-height: 1.45; word-break: break-word; }
  </style>
</head>
<body>
  <div class="card">
    <h1>Could not open Claude</h1>
    <p>{message}</p>
  </div>
</body>
</html>
"""


def load_config():
    if not os.path.isfile(_CONFIG_PATH):
        raise SystemExit(
            f"Missing {_CONFIG_PATH}. Run ./install.sh from this folder first."
        )
    with open(_CONFIG_PATH, encoding="utf-8") as f:
        return json.load(f)


def _path_and_query(path):
    parsed = urlparse(path)
    q = parse_qs(parsed.query)
    flat = {k: (v[0] if v else "") for k, v in q.items()}
    return parsed.path, flat


def _wants_json(handler, query):
    if query.get("format") == "json" or query.get("json") == "1":
        return True
    accept = handler.headers.get("Accept", "")
    parts = [p.strip().split(";")[0] for p in accept.split(",")]
    if "application/json" in parts and "text/html" not in accept:
        return True
    return False


def _setup_logging():
    logging.basicConfig(
        filename=_LOG_FILE,
        level=logging.INFO,
        format="%(asctime)s %(levelname)s %(message)s",
    )


def _trigger_claude(cfg):
    app_path = (cfg.get("claude_app_path") or "").strip()
    if not app_path:
        raise ValueError("config.json: claude_app_path is empty")
    if not os.path.isdir(app_path):
        raise ValueError(f"Claude app not found at: {app_path}")
    subprocess.run(["open", app_path], check=True)
    proc = (cfg.get("process_name") or "Claude").strip() or "Claude"
    for _ in range(20):
        time.sleep(0.15)
        if (
            subprocess.run(
                ["pgrep", "-x", proc],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            ).returncode
            == 0
        ):
            return True, None
    return False, None


def make_handler(cfg):
    class TriggerHandler(BaseHTTPRequestHandler):
        def do_GET(self):
            path, query = _path_and_query(self.path)
            if path not in TRIGGER_PATHS:
                self.send_error(404)
                return

            want_json = _wants_json(self, query)

            try:
                verified, _ = _trigger_claude(cfg)
                logging.info(
                    "Claude opened via GET from %s (verified=%s)",
                    self.client_address[0],
                    verified,
                )
                if want_json:
                    msg = (
                        "Claude desktop app opened successfully."
                        if verified
                        else "Claude launch started; process not detected yet."
                    )
                    self._send_json(
                        200,
                        {
                            "status": "ok",
                            "verified": verified,
                            "message": msg,
                        },
                    )
                else:
                    body = HTML_OK if verified else HTML_PENDING
                    self._send_html(200, body)
            except subprocess.CalledProcessError as e:
                logging.error("Failed to open Claude: %s", e)
                err_text = (
                    "The `open` command failed. Check claude_app_path in config.json "
                    "(must be the full path to Claude.app)."
                )
                if want_json:
                    self._send_json(500, {"status": "error", "message": err_text})
                else:
                    self._send_html(500, HTML_ERR.format(message=err_text))
            except Exception as e:
                logging.error("Unexpected error: %s", e)
                if want_json:
                    self._send_json(500, {"status": "error", "message": str(e)})
                else:
                    self._send_html(500, HTML_ERR.format(message=str(e)))

        def do_POST(self):
            self.do_GET()

        def _send_json(self, code, body):
            data = json.dumps(body).encode()
            self.send_response(code)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def _send_html(self, code, body):
            data = body.encode()
            self.send_response(code)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def log_message(self, fmt, *args):
            logging.info(fmt % args)

    return TriggerHandler


def main():
    _setup_logging()
    cfg = load_config()
    port = int(cfg.get("port", 8765))
    logging.info("Claude trigger server starting on port %d", port)
    handler = make_handler(cfg)
    server = HTTPServer(("127.0.0.1", port), handler)
    print(f"Claude trigger server on http://127.0.0.1:{port}")
    server.serve_forever()


if __name__ == "__main__":
    main()
