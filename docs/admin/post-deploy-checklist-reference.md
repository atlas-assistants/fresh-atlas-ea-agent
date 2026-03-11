# Post-Deploy Checklist

Run through this after completing all install steps. Check each item and note pass/fail.

---

## 1. OpenClaw Running

- [ ] `openclaw status` shows gateway running
- [ ] Agent responds to a DM in Slack ("hey, are you there?")

## 2. Workspace Files

- [ ] `ls ~/.openclaw/workspace/` shows: SOUL.md, USER.md, COMPANY.md, AGENTS.md, MEMORY.md, HEARTBEAT.md
- [ ] `grep '{{' ~/.openclaw/workspace/*.md` returns **zero** hits (no unreplaced tokens)

## 3. SQLite Databases

- [ ] `sqlite3 ~/.openclaw/workspace/tasks.db "SELECT count(*) FROM tasks;"` returns 0 (empty but valid)
- [ ] `sqlite3 ~/.openclaw/workspace/db/meetings.db ".tables"` shows `meetings`
- [ ] `sqlite3 ~/.openclaw/workspace/db/people.db ".tables"` shows `people`, `people_notes`
- [ ] `sqlite3 ~/.openclaw/workspace/db/learnings.db ".tables"` shows `learnings`

## 4. Skills Installed

- [ ] `ls ~/.openclaw/workspace/skills/` shows expected skill folders
- [ ] Each skill folder contains a `SKILL.md`

## 5. Cron Jobs

- [ ] `openclaw cron list` shows registered jobs
- [ ] SOD job scheduled (check time matches executive's timezone)
- [ ] EOD job scheduled
- [ ] Disabled skills (no API key) have `enabled: false`

## 6. Integrations

Check only the ones enabled for this client:

### Slack
- [ ] Bot responds in DM
- [ ] Bot can post to configured channels (send a test message)

### Google Calendar (if enabled)
- [ ] `bash scripts/google-api.sh calendar-today` returns valid JSON
- [ ] OAuth token exists at `~/.openclaw/secrets/google-oauth-token.json`

### Gmail (if enabled)
- [ ] `bash scripts/google-api.sh gmail-unread` returns valid JSON
- [ ] Scopes include `gmail.readonly`

### Fathom (if enabled)
- [ ] API key exists at `~/.openclaw/secrets/fathom-api-key`
- [ ] `curl -s -H "Authorization: Bearer $(cat ~/.openclaw/secrets/fathom-api-key)" https://api.fathom.video/v1/recordings?limit=1` returns JSON

### Zapier MCP (if enabled)
- [ ] `mcporter list` shows available tools
- [ ] Gmail label actions work (if inbox triage enabled)

## 7. Executive Dashboard (if installed)

- [ ] `curl -s http://localhost:18801` returns HTML
- [ ] Browser loads dashboard at Tailscale IP or localhost
- [ ] Org name and app name show correctly (not "Atlas Assistants" unless that's the client)
- [ ] North Star modal opens and shows client's mission/values

## 8. First Run Test

- [ ] Trigger SOD manually: DM the agent "run my start of day report"
- [ ] Report delivers to the correct Slack channel
- [ ] Report references the executive's actual calendar (if Google connected)
- [ ] Task board is accessible: DM the agent "show my tasks"

---

## Results

| Stage | Status | Notes |
|-------|--------|-------|
| OpenClaw | ✅ / ❌ | |
| Workspace | ✅ / ❌ | |
| Databases | ✅ / ❌ | |
| Skills | ✅ / ❌ | |
| Cron | ✅ / ❌ | |
| Integrations | ✅ / ❌ | |
| Dashboard | ✅ / ❌ / N/A | |
| First Run | ✅ / ❌ | |

**Overall:** PASS / FAIL

**Issues found:**
1. 
2. 
3. 

---

*Send completed checklist to the Atlas deployment team for tracking and package patches.*
