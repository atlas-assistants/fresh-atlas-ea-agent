---
name: start-of-day-report
description: "Daily Start of Day (SOD) report. Presents [EXECUTIVE_FIRST_NAME]'s schedule, flagged emails, session recap, task priorities, and [AGENT_NAME]'s planned work. Interactive — align on priorities then update task board and session log. Triggers on 'start of day', 'sod', 'morning briefing', 'daily briefing', 'brief me', 'start my day', 'what's on today'."
---

# Start of Day Report

[EXECUTIVE_FIRST_NAME]'s daily morning planning session. This is a **single-session interactive workflow** that runs entirely in the group DM.

**Important paths:**
- Task DB: `[WORKSPACE_ROOT]/tasks.db` (workspace root — NOT db/tasks.db)
- Reports log: `[WORKSPACE_ROOT]/reports/YYYY-MM-DD.md`
- Session log: `[WORKSPACE_ROOT]/memory/YYYY-MM-DD.md`
- Tasks CLI: `[WORKSPACE_ROOT]/tasks`

## Workflow

### Step 1: Gather Data

#### 1a. Today's Schedule
```bash
cd [WORKSPACE_ROOT]
./scripts/google-api.sh calendar | jq '.items[] | {summary, start: .start.dateTime, end: .end.dateTime, attendees: [.attendees[]?.email]}'
```
- List events with times and attendees
- Flag meetings that need prep
- Note gaps for deep work

#### 1b. Emails Needing Attention
```bash
cd [WORKSPACE_ROOT]
cat inbox-triage/$(TZ="[CLIENT_TIMEZONE]" date +%Y-%m-%d)-am.md 2>/dev/null
```
- If log exists: pull `## Needs Attention` — sender, subject, reason
- If missing: `./scripts/google-api.sh gmail "label:0-Needs-Attention" 5`
- If clean: "Inbox clear — nothing needs attention"

#### 1c. Session Recap
Read yesterday's session log (`memory/YYYY-MM-DD.md`):
- Summarize what was worked on
- Surface open items
- Note key decisions
- If no log: "No session log from yesterday"

#### 1d. Sacred Six Check
```sql
SELECT t.id, t.title, t.status, t.priority
FROM tasks t
JOIN task_tags tt ON tt.task_id = t.id
JOIN tags g ON g.id = tt.tag_id AND g.name = 'sacred-six'
ORDER BY CASE t.status WHEN 'done' THEN 1 ELSE 0 END, t.priority;
```

#### 1e. [EXECUTIVE_FIRST_NAME]'s Tasks
```bash
cd [WORKSPACE_ROOT]
sqlite3 tasks.db "SELECT id, title, status, priority, owner FROM tasks WHERE status NOT IN ('done', 'archive') ORDER BY CASE status WHEN 'today' THEN 0 WHEN 'in_progress' THEN 1 WHEN 'needs_review' THEN 2 WHEN 'backlog' THEN 3 END, priority"
```
- Recommend [EXECUTIVE_FIRST_NAME]'s Top 3 with reasoning (Sacred Six first)

#### 1f. [AGENT_NAME]'s Tasks
- Pick [AGENT_NAME]'s Top 3 with reasoning
- Prioritize: unblocking [EXECUTIVE_FIRST_NAME], advancing key projects, clearing needs_review

### Step 2: Present Briefing

Render using `references/briefing-template.md`. Include ALL sections.

End with: **"Here's my recommended plan. Want to adjust anything before we lock it in?"**

**STOP and wait for responses.** Do not proceed until [EXECUTIVE_FIRST_NAME] confirms.

### Step 3: Process Feedback

- **If [EA_FIRST_NAME] responds:** Process her changes, post updated plan, wait for [EXECUTIVE_FIRST_NAME]
- **If [EXECUTIVE_FIRST_NAME] adjusts:** Incorporate changes
- **If [EXECUTIVE_FIRST_NAME] confirms** (says "lock it in", "looks good", "approved", etc.): Proceed to Step 4

### Step 4: Lock In & Update

When [EXECUTIVE_FIRST_NAME] confirms:

1. **Clear stale tasks:**
```bash
sqlite3 [WORKSPACE_ROOT]/tasks.db "UPDATE tasks SET status = 'in_progress' WHERE status = 'today';"
```

2. **Move confirmed Top 3 to today:**
```bash
cd [WORKSPACE_ROOT]
./tasks update <id> --status today   # for each confirmed task
```

3. **Create new tasks** if any were added during review

4. **Write finalized report to reports log** — append to `reports/YYYY-MM-DD.md`:
```
## ☀️ Morning Briefing — [HH:MM [CLIENT_TZ_ABBREV]]

[Full briefing content including any modifications]

**Finalized [EXECUTIVE_FIRST_NAME]'s Top 3:**
1. #ID — Title
2. #ID — Title
3. #ID — Title

**Finalized [AGENT_NAME]'s Top 3:**
1. #ID — Title
2. #ID — Title
3. #ID — Title

**Modifications:** [changes from review, or "None"]
**Confirmed by [EXECUTIVE_FIRST_NAME] at:** [HH:MM [CLIENT_TZ_ABBREV]]

---
```

5. **Write to session log** — append to `memory/YYYY-MM-DD.md`:
```
## Morning Briefing [HH:MM UTC]

**[EXECUTIVE_FIRST_NAME]'s Top 3:**
1. #ID — Title
2. #ID — Title
3. #ID — Title

**[AGENT_NAME]'s Top 3:**
1. #ID — Title
2. #ID — Title
3. #ID — Title

**Key decisions:** [adjustments made]
**Open items:** [anything unresolved]
```

6. **Post confirmation:** "✅ Plan locked in. Task board updated, report logged. What do you want to tackle first?"

---

## Edge Cases

**Weekend:** Skip calendar/email, recap + tasks only. Ask about Monday planning.
**Empty task board:** Note it, ask [EXECUTIVE_FIRST_NAME] what to focus on.
**No yesterday log:** Skip recap, note it.
**Google API expired:** Note "API unavailable", skip those sections.
**[EXECUTIVE_FIRST_NAME] confirms with modifications:** Process changes AND confirm in one step.

---

## Trigger

This skill is triggered by an inter-session message from the main session (relayed from the SOD cron). When you receive a message saying to run the SOD, read this skill and follow it.

It can also be triggered manually by anyone in the group DM saying "run SOD", "morning briefing", "start of day", etc.
