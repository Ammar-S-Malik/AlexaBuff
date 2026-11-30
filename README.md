# Alexa-Buff

**Talk to Claude through your Amazon Echo, and let Claude talk back.**

Alexa-Claude is a small, self-hosted bridge between Alexa and [Claude Code](https://claude.com/claude-code) running on your Windows PC. Ask Claude anything by voice, keep a back-and-forth conversation going, and have Claude announce on your Echo when a long task finishes.

It costs nothing beyond the Claude subscription you already have: no API keys, no cloud servers, and only free tiers of the services it uses.

```
 You ──voice──▶ Echo ──▶ Alexa skill ──HTTPS──▶ ngrok tunnel ──▶ server.py on your PC ──▶ Claude Code
                 ▲                                                        │
                 └──────────── Voice Monkey announcement ◀────────────────┘  (slow answers, task updates)
```

## Features

- **Natural voice conversations.** Follow-up questions keep their context for 30 minutes.
- **Fast replies.** Claude Code stays running between questions, so simple answers take about 2 seconds.
- **Never cut off.** If an answer takes a while, ask "what did you find?" If you've walked away, your Echo announces it when it's ready.
- **Live weather** and web search built in.
- **Optional access to your files and GitHub,** read-only by default, with off-limits folders and confirmation before any change.
- **Announcements from any Claude Code chat:** say "let me know when it's done", and your Echo tells you.
- **One-click Start and Stop** desktop shortcuts.

## Requirements

| What | Cost | Why |
|---|---|---|
| Windows PC with Python 3.10+ | — | Runs the bridge; must be on while you use it |
| A Claude subscription (Pro or Max) | your existing plan | Answers come from Claude Code on your PC |
| Amazon Echo and an [Amazon developer account](https://developer.amazon.com/alexa/console/ask) | free | The Alexa skill (a private skill, not published) |
| [ngrok](https://ngrok.com) account | free | Gives Alexa a secure address that reaches your PC |
| [Voice Monkey](https://voicemonkey.io) account | free (200 announcements a month) | Lets your Echo speak without being asked |

## Setup

Allow about 20 minutes. The setup script installs and configures everything on your PC. The Amazon parts are a few clicks in your browser.

### 1. Create the Alexa skill
1. In the [Alexa Developer Console](https://developer.amazon.com/alexa/console/ask), sign in with the same Amazon account as your Echo, then click **Create Skill**.
2. Choose: any name (e.g. *Claude*), **English (US)**, type **Other → Custom**, hosting **Provision your own**, then **Start from scratch**.
3. Leave it open. You'll finish it in step 4.

### 2. Get your free accounts ready
- **ngrok:** sign up, then claim your free static domain under **Domains**.
- **Voice Monkey:**
  1. Sign in with Amazon, and enable the [Voice Monkey skill](https://voicemonkey.io/docs/getting-started/enable-skill.html) in the Alexa app.
  2. Create a **Speaker** and an **API token**.
  3. In the Alexa app, add a Routine: **When** *Smart Home → Alexa Voice Monkey v3 → VM Speakers → your speaker*, **Action** *Skills → Voice Monkey*, **From** *your Echo*.

### 3. Run setup
```powershell
git clone https://github.com/Ammar-S-Malik/AlexaBuff.git
cd AlexaBuff/alexa-claude
powershell -ExecutionPolicy Bypass -File setup.ps1
```
Setup does the following:
- installs the Python packages, Claude Code and ngrok if they're missing, and signs you in;
- asks for your skill ID, ngrok domain and Voice Monkey token, then lets you pick which Echo speaks;
- lets you choose what Claude may access;
- creates the desktop shortcuts and sends a test announcement.

Everything personal is saved in `%USERPROFILE%\.alexa-claude\`, never in this folder.

### 4. Finish the skill
Setup prints these steps at the end:
1. **Build → Interaction Model → JSON Editor:** paste [`skill/interaction-model.json`](alexa-claude/skill/interaction-model.json), set `"invocationName"` to the phrase you'll say, then click **Save** and **Build skill**.
2. **Build → Endpoint → HTTPS:** enter `https://<your-ngrok-domain>/`, and choose the *wildcard certificate* SSL option.
3. **Test tab:** set testing to **Development**.

### 5. Talk
Double-click **Start Alexa-Claude**, wait for *Ready*, and say **"Alexa, open \<your invocation name\>"**.

## Using it

| Say | What happens |
|---|---|
| *"Alexa, open \<name\>"* | Starts a fresh conversation |
| Anything | Claude answers, and keeps listening |
| *"What did you find?"* | Gets an answer that was still in progress |
| *"Repeat"* | Repeats the last answer |
| *"Exit Claude"* / *"Stop"* | Ends the conversation |

The conversation stays open about 30 seconds after Claude's last reply. During the silent part, start with *"Alexa, …"* to be heard.

## Configuration

Two files in `%USERPROFILE%\.alexa-claude\`, both written by setup:

**`config.json`** (private: it holds your Voice Monkey token). See [`config/config.example.json`](alexa-claude/config/config.example.json).

| Key | Default | |
|---|---|---|
| `model` | `haiku` | Use `sonnet` or `opus` for smarter but slower answers |
| `effort` | `low` | `medium` or `high` makes Claude think longer |
| `port` | `3000` | Local port for the server |

**`access.json`** sets what the Echo's Claude knows and can touch. See [`config/access.example.json`](alexa-claude/config/access.example.json). Changes apply the next time you open the skill.

| Key | |
|---|---|
| `name`, `about_me` | Who you are, so Claude can be personal |
| `file_access` | `none` (default), `read` or `readwrite` |
| `folders` | Where it may look (`~` is your home folder) |
| `blocked` | Always off-limits: app data, keys, credentials, these settings |
| `github` | `read` for read-only GitHub through the `gh` CLI |

## Security

- **Only your skill gets in.** Every request must carry Amazon's signature and your skill ID.
- **Locked down by default.** Claude runs in an empty folder with web search and weather only. File and GitHub access are opt-in.
- **No commands.** Even with file access, it can't run programs. The only exception is a fixed list of read-only `gh` commands.
- **Asks first.** With write access, Claude asks for confirmation before changing anything.
- **Mind the room.** Anyone who can talk to your Echo can talk to Claude, including a TV saying "Alexa". Prefer `read` over `readwrite` if that's a concern.

## Claude Code announcements

Setup can add a short instruction to your Claude Code settings so that any Claude Code chat can announce on your Echo, but **only when you ask** ("let me know when it's done", "call me back if something breaks"). See [`docs/claude-code-announcements.md`](alexa-claude/docs/claude-code-announcements.md). You can also announce anything yourself:

```powershell
python announce/alexa_say.py "Dinner's ready"
```

## Troubleshooting

See [`docs/troubleshooting.md`](alexa-claude/docs/troubleshooting.md). It covers Alexa+ mishearing skill names, the *"problem with the requested skill's response"* error, ngrok errors, and more.

## Project layout

```
alexa-claude/
├── setup.ps1                  one-time setup
├── start.ps1 / stop.ps1       what the desktop shortcuts run
├── server/server.py           the bridge: Alexa ⇄ Claude Code
├── announce/alexa_say.py      speaks on your Echo through Voice Monkey
├── skill/interaction-model.json   paste into the Alexa Developer Console
├── config/                    example settings files
└── docs/                      troubleshooting and extras
```

---

*Alexa-Claude is an independent project. It isn't affiliated with or endorsed by Amazon, Anthropic, ngrok or Voice Monkey. Amazon, Alexa and Echo are trademarks of Amazon.com, Inc. or its affiliates. Claude is a trademark of Anthropic, PBC.*
