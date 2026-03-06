---
name: end-of-day-report
description: "Daily wrap-up: what got done, what's still open, inbox check, and tomorrow's plan. Triggers on 'eod report', 'end of day', 'eod', 'wrap up the day', 'how'd today go', 'daily wrap', or runs automatically via cron."
---

# End of Day Report

Single-session daily wrap-up that runs entirely in the group DM. Gather data, post report, handle team review and confirmation, update task board — all in one session.

**Delivery:** Group DM ([EXECUTIVE_FIRST_NAME] + [EA_FIRST_NAME] + [AGENT_NAME]) — post via message tool to `[GROUP_DM_CHANNEL_ID]`

**Important paths:**
- Task DB: `[WORKSPACE_ROOT]/tasks.db` (workspace root — NOT db/tasks.db)
- Reports log: `[WORKSPACE_ROOT]/reports/YYYY-MM-DD.md`
- Session log: `[WORKSPACE_ROOT]/memory/YYYY-MM-DD.md`
- Tasks CLI: `[WORKSPACE_ROOT]/tasks`

---

## Workflow

### Step 1: Gather Data

#### 1a. Task Board

```bash
DB=[WORKSPACE_ROOT]/tasks.db
```

**Sacred Six:**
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
FROM tasks WHERE status = 'done' AND date(updated_at) = date('now', 'localtime')
ORDER BY updated_at DESC;

-- Today (flagged but not done)
SELECT id, title, priority, project_name, owner, notes, updated_at
FROM tasks WHERE status = 'today' ORDER BY priority, updated_at;

-- In progress
SELECT id, title, priority, project_name, owner, notes, updated_at
FROM tasks WHERE status = 'in_progress' ORDER BY priority, updated_at;

-- Needs review
SELECT id, title, project_name, notes FROM tasks WHERE status = 'needs_review';

-- Blocked
SELECT id, title, notes FROM tasks WHERE status = 'blocked';

-- Backlog high priority
SELECT id, title, project_name, due_date
FROM tasks WHERE status = 'backlog' AND priority = 'high'
ORDER BY due_date NULLS LAST LIMIT 5;
```

#### 1b. Transition Stale "Today" Tasks

Move incomplete `today` tasks to `in_progress`:
```bash
sqlite3 [WORKSPACE_ROOT]/tasks.db \
  "UPDATE tasks SET status='in_progress', updated_at=datetime('now') WHERE status='today';"
```

#### 1c. Calendar (Today + Tomorrow)

```bash
cd [WORKSPACE_ROOT]
./scripts/google-api.sh calendar-today
./scripts/google-api.sh calendar-tomorrow
```

#### 1d. Inbox Check

```bash
cd [WORKSPACE_ROOT]
cat inbox-triage/$(TZ="[CLIENT_TIMEZONE]" date +%Y-%m-%d)-pm.md 2>/dev/null
```
- If missing, try `-am.md`
- If both missing: `./scripts/google-api.sh gmail "label:0-Needs-Attention" 5`
- If clean: "Inbox clear"

#### 1e. Today's Session Log

Read `memory/YYYY-MM-DD.md` for context, decisions, checkpoints.

### Step 2: Compose & Post Report

Format:

```
📋 **EOD — [Weekday, Month Day]**

**🏆 Sacred Six** ({X}/6 done this week)
1. ✅/⭕/🚧 {#id: task title}
*On pace / Behind — [one honest sentence]*

**✅ Done Today**
- [Task or outcome — one line each]

**🔄 Still In Flight**
- [#ID] [Title] — [status, what's left]
- ⚠️ Flag tasks in_progress > 3 days

**⏳ Waiting on You**
- [#ID] [Title] — [what's needed from [EXECUTIVE_FIRST_NAME]]

**🚧 Blocked**
- [#ID] [Title] — [blocker]

**📬 Inbox Flag**
- [Sender / Subject] — [why it needs attention]

**📅 Tomorrow**
*Meetings:* [Time] [Name] — flag prep needs
*Recommended Top 3:*
1. [pick — be opinionated]
2.
3.
*Heads up:* [time-sensitive items]

**⚡ [AGENT_NAME]'s Update**
- What I worked on today
- Decisions needed from [EXECUTIVE_FIRST_NAME]
- What I'm tackling next
```

End with: **"Review the report and let me know if anything needs adjusting. Once confirmed, I'll update the task board and log the finalized report."**

**Post via the message tool:**
```
message tool: action=send, channel=[PRIMARY_CHANNEL], target=[GROUP_DM_CHANNEL_ID]
```

Split if >3000 chars. After posting, reply NO_REPLY (the message tool already delivered it).

**STOP and wait for responses.** Do not proceed until [EXECUTIVE_FIRST_NAME] confirms.

### Step 3: Process Feedback

- **If [EA_FIRST_NAME] responds:** Process her changes, post updated summary, wait for [EXECUTIVE_FIRST_NAME]
- **If [EXECUTIVE_FIRST_NAME] adjusts:** Incorporate changes
- **If [EXECUTIVE_FIRST_NAME] confirms** (says "looks good", "lock it in", etc.): Proceed to Step 4

### Step 4: Lock In & Update

When [EXECUTIVE_FIRST_NAME] confirms:

1. **Capture any additional completed tasks** [EXECUTIVE_FIRST_NAME] mentions — mark done in DB
2. **Process open item triage** if [EXECUTIVE_FIRST_NAME] flags any:
   - Still important, [EXECUTIVE_FIRST_NAME] owns → keep as-is
   - Delegate → update owner
   - No longer relevant → archive
   - Needs info → add note, mark blocked
3. **Confirm tomorrow's Top 3** — adjust if [EXECUTIVE_FIRST_NAME] changes them
4. **Capture learnings** if [EXECUTIVE_FIRST_NAME] shares any:
   - Permanent fact → MEMORY.md
   - Preference → MEMORY.md
   - Pattern/lesson → learnings.db
   - One-off context → memory/YYYY-MM-DD.md
5. **Write finalized report to reports log** — append to `reports/YYYY-MM-DD.md`:
   ```
   ## 🌆 EOD Report — [HH:MM [CLIENT_TZ_ABBREV]]

   [Full report content including modifications]

   **Modifications:** [list changes, or "None"]
   **Tomorrow's Confirmed Top 3:**
   1. #ID — Title
   2. #ID — Title
   3. #ID — Title
   **Confirmed by [EXECUTIVE_FIRST_NAME] at:** [HH:MM [CLIENT_TZ_ABBREV]]

   ---
   ```
6. **Write EOD checkpoint** — append to `memory/YYYY-MM-DD.md`:
   ```
   ## EOD Checkpoint [HH:MM UTC]
   **Sacred Six:** [X/6 done this week]
   **Completed today:** [count] — [brief list]
   **In progress:** [count]
   **Top priority tomorrow:** [item]
   **Inbox flags:** [count or "clear"]
   ```
7. **Post confirmation** via message tool: "✅ EOD locked in. Task board updated, report logged. Have a good evening."

---

## Edge Cases

**Weekend (Friday EOD):** Handled by Weekly Review skill instead.
**Light day:** Be honest: "Light day on tasks — focus was on [X]"
**[EXECUTIVE_FIRST_NAME] confirms with modifications:** Process changes AND confirm in one step.
**Google API expired:** Note "API unavailable", skip those sections.

## Tone

- Honest and punchy — if today was light, say so
- Tomorrow's Top 3 should be opinionated, not a backlog dump
- Flag slippage plainly — [AGENT_NAME]'s job to surface it, not soften it

## Trigger

This skill is triggered by an inter-session message from the main session (relayed from the EOD cron). When you receive a message saying to run the EOD, read this skill and follow it.

It can also be triggered manually by anyone in the group DM saying "run EOD", "end of day", "wrap up", etc.

## Cron Configuration

```
Schedule: 0 23 * * 1-4 (UTC) = 4:00 PM [CLIENT_TZ_ABBREV] Mon-Thu
Friday: handled by Weekly Review skill
Cron → main session → sessions_send to group DM session
```
