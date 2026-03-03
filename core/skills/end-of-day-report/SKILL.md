---
name: end-of-day-report
description: "Daily wrap-up: what got done, what's still open, inbox check, and tomorrow's plan. Triggers on 'eod report', 'end of day', 'eod', 'wrap up the day', 'how'd today go', 'daily wrap', or runs automatically via cron."
---

# End of Day Report

Two-phase daily wrap-up. Phase 1 (cron) generates the report and delivers it to [EXECUTIVE_FIRST_NAME]'s DM. Phase 2 (interactive, triggered when [EXECUTIVE_FIRST_NAME] replies) takes action on open items, updates the task board, and captures learnings.

Keep it to a 5-minute check-in. This is a close-out ritual, not a planning session.

---

## Phase 1: Generate & Deliver

### Step 1 — Pull Task Board Data

Run these queries against the task DB:

```bash
DB=$WORKSPACE/tasks.db
```

**Sacred Six — weekly commitments:**
```sql
SELECT t.id, t.title, t.status, t.priority
FROM tasks t
JOIN task_tags tt ON tt.task_id = t.id
JOIN tags g ON g.id = tt.tag_id AND g.name = 'sacred-six'
ORDER BY CASE t.status WHEN 'done' THEN 1 ELSE 0 END, t.priority;
```

```sql
-- Completed today
SELECT id, title, project_name, owner
FROM tasks
WHERE status = 'done'
  AND date(updated_at) = date('now', 'localtime')
ORDER BY updated_at DESC;

-- Today (flagged for today but not yet done — transition to in_progress at EOD)
SELECT id, title, priority, project_name, owner, notes, updated_at
FROM tasks
WHERE status = 'today'
ORDER BY priority, updated_at;

-- In progress
SELECT id, title, priority, project_name, owner, notes, updated_at
FROM tasks
WHERE status = 'in_progress'
ORDER BY priority, updated_at;

-- Needs review (waiting on [EXECUTIVE_FIRST_NAME])
SELECT id, title, project_name, notes
FROM tasks
WHERE status = 'needs_review';

-- Blocked
SELECT id, title, notes
FROM tasks
WHERE status = 'blocked';

-- Backlog high priority (surface for tomorrow planning)
SELECT id, title, project_name, due_date
FROM tasks
WHERE status = 'backlog' AND priority = 'high'
ORDER BY due_date NULLS LAST
LIMIT 5;
```

### Step 1b — Transition "Today" Tasks to "In Progress"

Any task still in `today` status at EOD didn't get completed — move it to `in_progress` so it carries forward:

```bash
sqlite3 $WORKSPACE/tasks.db \
  "UPDATE tasks SET status='in_progress', updated_at=datetime('now') WHERE status='today';"
```

Run this before generating the report. These tasks will appear in **🔄 Still In Flight** below.

### Step 2 — Pull Calendar (Today & Tomorrow)

```bash
bash $WORKSPACE/scripts/google-api.sh calendar-today
bash $WORKSPACE/scripts/google-api.sh calendar-tomorrow
```

Use today's meetings to note outcomes/decisions where visible. Use tomorrow's meetings to flag anything that needs prep.

### Step 3 — Check Inbox (Needs Attention)

Read today's afternoon inbox triage log:
```bash
cat $WORKSPACE/inbox-triage/$(TZ="${AGENT_TIMEZONE:-America/New_York}" date +%Y-%m-%d)-pm.md 2>/dev/null
```
- If log exists: pull the `## Needs Attention` section — list each item with sender, subject, reason
- If afternoon log is missing, try morning log: `-am.md` instead
- If both missing: fall back to `bash $WORKSPACE/scripts/google-api.sh gmail "label:0-Needs-Attention" 5`
- If inbox is clean, note "Inbox clear"

Flag in the report — [EXECUTIVE_FIRST_NAME] will action them, this is just a catch.

### Step 4 — Read Today's Log

Read `memory/[YYYY-MM-DD].md` for context on what was worked on, decisions made, and any earlier checkpoints. This fills gaps the task board might not capture.

### Step 5 — Compose & Deliver the Report

Format the report as follows, then deliver to [EXECUTIVE_FIRST_NAME]'s DM via Discord.

---

**📋 EOD — [Weekday, Month Day]**

**🏆 Sacred Six** ({X}/6 done this week)
{Check each one — ✅ done, ⭕ still open, 🚧 blocked}
1. ✅/⭕/🚧 {#id: task title}
2. ...
*On pace / Behind — [one honest sentence on where the week stands against the Sacred Six]*

**✅ Done Today**
- [Task or outcome — one line each]
- [Include meetings that produced a clear decision or next step]
- If nothing completed: "Light day on tasks — focus was on [X]."

**🔄 Still In Flight**
- [Task #ID] [Title] — [brief status, what's left]
- ⚠️ Flag any task that's been in_progress > 3 days without an update

**⏳ Waiting on You**
- [Task #ID] [Title] — [what's needed from [EXECUTIVE_FIRST_NAME]]
- Skip section if none

**🚧 Blocked**
- [Task #ID] [Title] — [blocker + what needs to happen to unblock]
- Skip section if none

**📬 Inbox Flag**
- [Sender / Subject] — [one line on what it is and why it might need attention]
- "Inbox clear" if nothing notable

**📅 Tomorrow**
*Meetings:* [Time] [Name] — flag anything that needs prep
*Top 3 for tomorrow:*
1. [Priority pick — be opinionated, don't just list the backlog]
2.
3.
*Heads up:* [Anything time-sensitive or at risk — skip if nothing]

**⚡ [AGENT_NAME]'s Update**
- What I worked on today
- Any decisions I need from [EXECUTIVE_FIRST_NAME]
- What I'm tackling next

---

*Reply with: (1) anything I missed, (2) open items to triage, (3) any learnings to capture*

---

### Step 6 — Write EOD Checkpoint to Daily Log

Append to `memory/[YYYY-MM-DD].md`:

```
## EOD Checkpoint [HH:MM MST]
**Sacred Six:** [X/6 done this week]
**Completed today:** [count] — [brief list]
**In progress:** [count]
**Top priority tomorrow:** [item]
**Inbox flags:** [count or "clear"]
```

---

## Phase 2: Interactive Review

Triggered when [EXECUTIVE_FIRST_NAME] replies to the EOD report in Slack DM. Work through each item conversationally — keep it tight.

### 2a — Capture Missed Tasks

Ask: *"Anything else you got done today that's not captured?"*

If yes → mark complete in task board:
```bash
sqlite3 $WORKSPACE/tasks.db \
  "UPDATE tasks SET status='done', updated_at=datetime('now') WHERE id=[ID];"
```

If it's a new task not on the board → add it as done:
```bash
sqlite3 $WORKSPACE/tasks.db \
  "INSERT INTO tasks (title, status, priority, owner, created_at, updated_at) \
   VALUES ('[title]', 'done', 'low', '[EXECUTIVE_FIRST_NAME]', datetime('now'), datetime('now'));"
```

### 2b — Open Items Triage

For each in_progress task that [EXECUTIVE_FIRST_NAME] flags as needing a decision, run through:

| Decision | Action |
|---|---|
| Still important, [EXECUTIVE_FIRST_NAME] owns it | Keep as-is, update notes if needed |
| Still important, can delegate | Update owner: `"UPDATE tasks SET owner='[name]' WHERE id=[ID];"` |
| No longer relevant | Archive: `"UPDATE tasks SET status='archive' WHERE id=[ID];"` |
| Needs more info before deciding | Add note, mark blocked |

Don't triage every open item unprompted — only ones [EXECUTIVE_FIRST_NAME] flags or that have been stale > 5 days.

### 2c — Capture Learnings

Ask: *"Any decisions, preferences, or facts worth remembering from today?"*

Route what [EXECUTIVE_FIRST_NAME] shares to the right place:

| Type | Where it goes |
|---|---|
| Permanent fact about [EXECUTIVE_FIRST_NAME], Atlas, or team | Append to `MEMORY.md` under the right section |
| Preference or working style | Append to `MEMORY.md` → Learned Preferences |
| Repeated pattern or lesson | Append to `.learnings/LEARNINGS.md` |
| One-off context for this week | Append to `memory/[YYYY-MM-DD].md` |

Be specific when writing. Don't pad. One clear sentence beats three vague ones.

### 2d — Confirm Top 3 for Tomorrow

If [EXECUTIVE_FIRST_NAME] wants to adjust the Top 3, update task notes or priority accordingly. Make sure tomorrow's priorities are set before closing out.

---

## Slack Delivery

Deliver the report to `#daily-reporting` on Slack.

**Send the report:**
```
message tool: action=send, channel=slack, target=#daily-reporting
Message: "🌆 **End of Day Report** — {date formatted like 'Friday, Feb 27'}\n\n{full report content}"
```

If the report is too long for one message (>3000 chars), split into multiple messages.

## Reports Log

After delivering to Slack, append the **complete** Phase 1 report to the daily reports log. Include ALL sections — not just a summary snippet:

```
$WORKSPACE/reports/YYYY-MM-DD.md
```

Format to append:
```
## 🌆 EOD Report — [HH:MM MST]

[Full report content here]

---
```

Create the file if it doesn't exist (morning briefing may have already created it). This log is how the main session recovers context when [EXECUTIVE_FIRST_NAME] replies in #daily-reporting.

---

## Tone

- Honest and punchy — if today was light, say so
- Tomorrow's Top 3 should be opinionated, not just a backlog dump
- Flag slippage plainly — it's [AGENT_NAME]'s job to surface it, not soften it
- Phase 2 is conversational, not formal — match [EXECUTIVE_FIRST_NAME]'s energy
