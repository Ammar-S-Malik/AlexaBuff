"""Make your Alexa speak, via the Voice Monkey announcement API.

Usage:
  python alexa_say.py "Your build finished."   # say anything
  python alexa_say.py --hook                    # for Claude Code hooks (reads hook JSON on stdin)

Settings (environment variables win over the file):
  VOICEMONKEY_TOKEN   your Voice Monkey API token
  VOICEMONKEY_DEVICE  Voice Monkey speaker device ID (comma-separate for several)
  or "token" and "device" in ~/.alexa-claude/config.json (written by setup.ps1)

Standard library only, so it runs with any Python 3.8+.
"""

import json
import os
import re
import sys
import urllib.error
import urllib.request
from pathlib import Path

API_URL = "https://api-v3.voicemonkey.io/announce"
CONFIG_FILES = [Path.home() / ".alexa-claude.json",            # older location
                Path.home() / ".alexa-claude" / "config.json"]  # current location; wins
MAX_SPOKEN_CHARS = 300


def load_config():
    cfg = {}
    for path in CONFIG_FILES:
        try:
            cfg.update(json.loads(path.read_text(encoding="utf-8-sig")))
        except (OSError, ValueError):
            pass
    token = os.environ.get("VOICEMONKEY_TOKEN") or cfg.get("token")
    device = os.environ.get("VOICEMONKEY_DEVICE") or cfg.get("device")
    return token, device


def speakable(text, limit=MAX_SPOKEN_CHARS):
    """Strip markdown and trim to the first sentence or two."""
    text = re.sub(r"```.*?```", " ", text, flags=re.S)
    text = re.sub(r"`([^`]*)`", r"\1", text)
    text = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", text)
    text = re.sub(r"[*_#>|]", "", text)
    text = re.sub(r"\s+", " ", text).strip()
    if len(text) <= limit:
        return text
    cut = text[:limit]
    end = max(cut.rfind(". "), cut.rfind("! "), cut.rfind("? "))
    return (cut[: end + 1] if end > 60 else cut.rsplit(" ", 1)[0] + "...")


def announce(speech):
    token, device = load_config()
    if not token or not device:
        print("alexa_say: no Voice Monkey token/device. Run setup.ps1 or see README.md.",
              file=sys.stderr)
        return False
    body = json.dumps({"token": token, "device": device, "speech": speech}).encode("utf-8")
    req = urllib.request.Request(API_URL, data=body, method="POST",
                                 headers={"Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=8) as resp:
            return 200 <= resp.status < 300
    except (urllib.error.URLError, OSError) as e:
        print(f"alexa_say: announcement failed: {e}", file=sys.stderr)
        return False


def last_assistant_text(transcript_path):
    """Pull the last assistant text out of a Claude Code transcript (JSONL)."""
    try:
        lines = Path(transcript_path).read_text(encoding="utf-8").splitlines()
    except OSError:
        return ""
    for line in reversed(lines):
        try:
            entry = json.loads(line)
        except ValueError:
            continue
        msg = entry.get("message") or {}
        if entry.get("type") != "assistant" and msg.get("role") != "assistant":
            continue
        content = msg.get("content")
        if isinstance(content, str) and content.strip():
            return content
        if isinstance(content, list):
            text = " ".join(b.get("text", "") for b in content
                            if isinstance(b, dict) and b.get("type") == "text").strip()
            if text:
                return text
    return ""


def from_hook(event):
    """Build the sentence to speak for a Claude Code hook event."""
    name = event.get("hook_event_name", "")
    project = Path(event.get("cwd") or ".").name or "your project"
    if name == "Notification":
        return f"Claude needs you in {project}. " + speakable(event.get("message", ""), 200)
    if name == "Stop":
        text = event.get("last_assistant_message") or last_assistant_text(event.get("transcript_path", ""))
        summary = speakable(text) if text else "it's ready for you."
        return f"Update from Claude in {project}: {summary}"
    return ""


def main():
    if len(sys.argv) > 1 and sys.argv[1] == "--hook":
        if os.environ.get("ALEXA_CLAUDE_CHILD"):
            return 0  # this Claude Code run was started by the Alexa server; it announces itself
        try:
            event = json.load(sys.stdin)
        except ValueError:
            return 0
        speech = from_hook(event)
        if speech:
            announce(speech)
        return 0  # never block Claude Code because a speaker was unreachable
    text = " ".join(sys.argv[1:]).strip() or sys.stdin.read().strip()
    if not text:
        print(__doc__)
        return 1
    return 0 if announce(speakable(text, 1000)) else 1


if __name__ == "__main__":
    sys.exit(main())
