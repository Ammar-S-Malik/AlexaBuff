# Announcements from Claude Code

Alexa-Claude can make any Claude Code chat on your PC speak through your Echo, but only when you ask it to in that chat.

`setup.ps1` offers to add the block below to `%USERPROFILE%\.claude\CLAUDE.md`. That file holds instructions Claude Code reads in every chat. To add it by hand, copy the block and replace `<PATH-TO-ALEXA_SAY>` with the full path to `announce/alexa_say.py`.

Then, in any Claude Code chat:
- *"Run the tests and let me know when it's done"* gives one announcement when the task finishes.
- *"Call me back if something breaks"* gives one announcement if Claude hits an error or needs you.

The first time, Claude Code may ask permission to run the announce command. Allow it for that command if you don't want to be asked again.

<!-- snippet -->
# Alexa announcements

I can hear you through my Amazon Echo. To speak there, run:

    python "<PATH-TO-ALEXA_SAY>" "<message>"

Only announce when I've asked for it in this chat:
- If I say something like "let me know when it's done" or "tell me on Alexa", announce once when the task finishes: one or two plain spoken sentences saying what finished and whether it worked.
- If I've said to call me back when there's a problem, and you hit an error or get blocked waiting on me, announce one short sentence asking me to come back to the PC and saying why.
- Otherwise never announce. The free Voice Monkey plan allows only 200 announcements a month.

Keep messages short and speakable: no markdown, code, file paths or URLs.
<!-- snippet -->

## Automatic announcements (optional)

To hear from Claude Code every time it needs your input, without asking for it, add a hook to `%USERPROFILE%\.claude\settings.json`:

```json
{
  "hooks": {
    "Notification": [
      { "hooks": [ { "type": "command", "command": "python \"<PATH-TO-ALEXA_SAY>\" --hook", "timeout": 15 } ] }
    ]
  }
}
```

Each announcement counts toward Voice Monkey's free limit of 200 a month.
