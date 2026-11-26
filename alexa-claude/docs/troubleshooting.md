# Troubleshooting

## Alexa says "There was a problem with the requested skill's response"
The skill couldn't reach your server.
- Double-click **Start Alexa-Claude** and wait for *Ready*.
- Open `https://<your-ngrok-domain>/` in a browser. You should see *alexa-claude server is running*.
- If it's running but Alexa still fails, check the **Alexa-Claude server** window. `Skill ID Verification failed` means the `skill_id` in `config.json` doesn't match your skill. Re-run `setup.ps1`.

## Alexa opens a different skill, or "can't find" yours
This is common on **Alexa+**, which interprets speech instead of matching exact skill names.
- **The name sounds like something else.** "Claude" is often heard as "cloud". Names that sound like a brand ("serious" → SiriusXM) or an object ("toaster") get redirected. Use two plain words that don't sound like anything else.
- **Check what Alexa heard:** Alexa app → *Settings → Alexa Privacy → Review Voice History*.
- **Language:** the Echo's language must match the skill's: *Devices → your Echo → Language → English (United States)*. Or add your language to the skill.
- **Account:** the Echo must be on the same Amazon account as the developer console. Your skill should appear in the Alexa app under *Skills & Games → Your Skills → Dev*.
- **Last resort:** switch the Echo back to classic Alexa, which opens skills by exact name.

Typing the phrase in the developer console's **Test** tab is the quickest way to check the skill itself is fine.

## ngrok
- **`ERR_NGROK_121` / agent too old:** run `ngrok update`.
- **`unknown flag: --url`:** your ngrok is old. Run `ngrok update`.
- **`ERR_NGROK_8012`:** the tunnel is up but the server isn't. Restart with **Stop**, then **Start Alexa-Claude**.

## Voice Monkey
- **`UNAUTHORIZED` / `INVALID_TOKEN`:** the token in `config.json` is missing or wrong. Re-run `setup.ps1` and paste a fresh one from https://app.voicemonkey.io/tokens.
- **The command works but the Echo is silent:** the Alexa Routine for your Voice Monkey speaker is missing (see README step 2).
- **Announcements stop mid-month:** you've used the free plan's 200 announcements. They resume next month.

## Claude
- **"Claude Code isn't signed in":** run `claude auth login`.
- **Answers are slow:** most of the time goes to web lookups. Simple questions take about 2 seconds. Check that `model` in `config.json` is `haiku`.
- **"Claude Code keeps stopping":** see `%USERPROFILE%\.alexa-claude\claude-errors.log`.
- **`'claude' is not recognized`:** open a new PowerShell window after installing, so it picks up the updated PATH.
