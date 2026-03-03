---
name: weekly-review-and-planning
description: "Friday weekly review and planning session. Covers the week's accomplishments, goal alignment, open items triage, next week priorities, and learning capture. Triggers on 'weekly review', 'week in review', 'weekly planning', 'plan next week', 'weekly wrap', or runs automatically via cron on Fridays at 4pm MST."
---

# Weekly Review & Planning

The most important 30 minutes of the week. Two phases: Phase 1 (cron) generates a full week-in-review report and delivers it to [EXECUTIVE_FIRST_NAME]. Phase 2 (interactive, when [EXECUTIVE_FIRST_NAME] replies) plans next week together — priorities, triage, learnings.

This runs at a higher altitude than the EOD report. Connect dots, not just tasks. Ask harder questions. Make sure the week's work actually moved the needle on what matters.

---

## Phase 1: Generate & Deliver

### Step 0 — Last Week's Sacred Six Scorecard

Before anything else, check how last week's Sacred Six landed:

```sql
-- Count completed vs total from current sacred-six tags
SELECT
  COUNT(*) as total,
  SUM(CASE WHEN t.status = 'done' THEN 1 ELSE 0 END) as completed,
  GROUP_CONCAT(t.title, ' | ') as tasks
FROM tasks t
JOIN task_tags tt ON t.id = tt.task_id
JOIN tags g ON g.id = tt.tag_id
WHERE g.name = 'sacred-six';
```

Open the report with: "Last week's Sacred Six: X/6 completed" and list which ones landed vs didn't.

### Step 1 — Pull the Full Week from the Task Board

```bash
DB=$WORKSPACE/tasks.db
```

```sql
-- Completed this week
SELECT id, title, project_name, owner, updated_at
FROM tasks
WHERE status = 'done'
  AND date(updated_at) >= date('now', 'localtime', '-6 days')
ORDER BY updated_at DESC;

-- Still in progress (note age)
SELECT id, title, priority, project_name, owner, notes,
       updated_at,
       CAST(julianday('now') - julianday(updated_at) AS INTEGER) AS days_stale
FROM tasks
WHERE status = 'in_progress'
ORDER BY days_stale DESC, priority;

-- Needs review ([EXECUTIVE_FIRST_NAME]'s action required)
SELECT id, title, project_name, notes, updated_at
FROM tasks
WHERE status = 'needs_review';

-- Blocked
SELECT id, title, notes, updated_at
FROM tasks
WHERE status = 'blocked';

-- High priority backlog (candidates for next week)
SELECT id, title, project_name, due_date, priority
FROM tasks
WHERE status = 'backlog' AND priority IN ('high', 'med')
ORDER BY priority, due_date NULLS LAST
LIMIT 10;

-- Activity log this week (what actually happened)
SELECT t.title, al.action, al.notes, al.created_at
FROM activity_log al
JOIN tasks t ON al.task_id = t.id
WHERE date(al.created_at) >= date('now', 'localtime', '-6 days')
ORDER BY al.created_at DESC
LIMIT 30;
```

### Step 2 — Pull the Week's Calendar

```bash
# This week (Mon–Fri)
bash $WORKSPACE/scripts/google-api.sh calendar-range \
  "[Monday ISO]" "[Saturday ISO]"

# Next week (Mon–Fri)
bash $WORKSPACE/scripts/google-api.sh calendar-range \
  "[Next Monday ISO]" "[Next Saturday ISO]"
```

Use this week's calendar to:
- Note which meetings produced decisions or actions
- Identify time actually spent vs intended focus

Use next week's calendar to:
- Preview key meetings and flag anything needing prep
- Spot scheduling conflicts or heavy days
- Identify focus blocks or lack thereof

### Step 3 — Read the Week's Daily Logs

Read each daily log from this week:
```
memory/[YYYY-MM-DD].md  (Mon through Fri)
```

Look for: decisions made, blockers that came up, things that got deprioritized, mood/energy patterns, anything that didn't make it to the task board.

### Step 4 — Check Inbox

```bash
bash $WORKSPACE/scripts/google-api.sh gmail-needs-attention
```

Flag anything starred or marked important that hasn't been addressed this week. Weekly review is a good time to clear the decks.

### Step 5 — Compose & Deliver the Report

Format the report as follows and deliver to `#daily-reporting`.

---

**📋 Weekly Review — Week of [Mon Date] – [Fri Date]**

---

**✅ Week in Review**

*Completed this week:*
- [Task / outcome — one line each]
- Group by project if helpful

*Key wins:*
- [The 1–3 things that actually moved the needle — be specific]
- Not just what got done, but what mattered

*What slipped:*
- [Anything planned that didn't happen, or took longer than expected]
- No judgement, just honest accounting

*Time & focus:*
- [How did the week actually get spent vs what was intended?]
- [Were there recurring interruptions or context switches worth noting?]

---

**🎯 Big Three Goals Check**

Atlas's three quarterly goals. Check each one directly — green (on track), yellow (needs attention), red (off track / stalled). Don't hedge.

Read `second-brain/big-three-goals.md` for the current quarter's goals and context.

1. **Hybrid EA + AI Offer** — What moved here this week? What's the blocker or next step?
2. **Content Engine** — Progress made, what's stalled, what's the next action?
3. **CoS Agent Deployment** — Where does the build stand? Any client-readiness signals?

For each: one sentence on status + one sentence on what needs to happen next week to stay green.

---

**🔄 Open Items Triage**

For everything still in_progress or blocked, give a status and flag anything stale:

- [Task #ID] [Title] — [status / age / recommendation]
- Anything stale > 5 days: recommend keep / delegate / archive
- Anything blocked: what's the unblock path?

*Waiting on [EXECUTIVE_FIRST_NAME] (needs_review):*
- [Task #ID] [Title] — [what's needed]

---

**📅 Next Week Preview**

*Key meetings:*
- [Day, Time] [Meeting] — [flag if prep needed]
- Recurring standups: note only if something specific is coming up
- Flag: heavy days, back-to-backs, or days with no focus blocks

*Suggested focus blocks:*
- [Day]: [suggested focus area based on priorities]

*Watch list:*
- [Anything time-sensitive, a commitment due, or a deadline approaching]

---

**🏆 Next Week's Sacred Six**

The six tasks [EXECUTIVE_FIRST_NAME] is committing to complete next week. Propose candidates from the task board, backlog, and goals check — but [EXECUTIVE_FIRST_NAME] confirms the final six in Phase 2.

Each Sacred Six task should be:
- Specific and completable within the week (not a vague goal)
- Tied to at least one Big Three Goal where possible
- Realistic given next week's calendar load

Propose 8–10 candidates with a short rationale, so [EXECUTIVE_FIRST_NAME] has options to pick from:

1. [Candidate] — [which goal it serves / why this week]
2. [Candidate] — [rationale]
3. [Candidate] — [rationale]
4. [Candidate] — [rationale]
5. [Candidate] — [rationale]
6. [Candidate] — [rationale]
7. [Candidate] — [rationale]
8. [Candidate] — [rationale]

*After [EXECUTIVE_FIRST_NAME] confirms the Sacred Six in Phase 2, tag each task in the DB with `sacred-six` and note the week.*

---

**📬 Inbox**
- [Starred / needs attention items]
- "Clear" if nothing flagged

---

**⚡ [AGENT_NAME]'s Week**

*Completed:*
- [Skills built, crons set up, research done, infrastructure improved]

*In progress / planned for next week:*
- [What I'm working on and what's coming]

*Need from [EXECUTIVE_FIRST_NAME]:*
- [Any decisions, approvals, or input required]

---

*Reply with: (1) anything I missed from the week, (2) adjustments to next week's Top 3, (3) any open items to close out, (4) learnings or decisions to capture*

---

### Step 6 — Write Weekly Checkpoint to Log

Append to this week's Friday log (`memory/[YYYY-MM-DD].md`):

```
## Weekly Review Checkpoint [HH:MM MST]
**Week summary:** [2–3 sentence narrative of the week]
**Big Three status:** Hybrid=[green/yellow/red] | Content=[green/yellow/red] | CoS=[green/yellow/red]
**Sacred Six completed:** [X/6 from last week]
**Next week's Sacred Six:** [brief list]
**Key decision/learning:** [if any]
```

---

## Phase 2: Interactive Planning

Triggered when [EXECUTIVE_FIRST_NAME] replies to the weekly review in Slack. This is the planning conversation — keep it focused and forward-looking.

### 2a — Confirm the Sacred Six

Walk [EXECUTIVE_FIRST_NAME] through the proposed candidates. He picks six. Once confirmed:

1. Make sure each is on the task board (add any missing ones)
2. Tag all six with `sacred-six` — clear last week's tags first:

```sql
-- Clear previous week's sacred-six tags
DELETE FROM task_tags WHERE tag_id = (SELECT id FROM tags WHERE name = 'sacred-six');

-- Tag this week's six (repeat for each ID)
INSERT OR IGNORE INTO tags (name) VALUES ('sacred-six');
INSERT INTO task_tags (task_id, tag_id)
  SELECT [TASK_ID], id FROM tags WHERE name = 'sacred-six';
```

3. Note the confirmed Sacred Six in this week's log entry under the weekly checkpoint.

4. **Record Sacred Six history:**
```sql
INSERT INTO sacred_six_history (week_start, week_end, task_ids, task_titles, completed, total)
VALUES (
  date('now', 'weekday 1', '-7 days'),
  date('now', 'weekday 5'),
  '[comma-separated IDs]',
  '[comma-separated titles]',
  (SELECT COUNT(*) FROM tasks t JOIN task_tags tt ON t.id = tt.task_id JOIN tags g ON g.id = tt.tag_id WHERE g.name = 'sacred-six' AND t.status = 'done'),
  6
);
```

5. **Update dashboard-state.json** with Big Three RAG status:
```python
import json
path = '$WORKSPACE/dashboard-state.json'
with open(path, 'r') as f:
    state = json.load(f)
# Update each goal's status and note based on Phase 1 assessment
state['bigThree'][0]['status'] = 'green|yellow|red'  # Hybrid EA+AI
state['bigThree'][0]['note'] = '[one-line status from this review]'
state['bigThree'][1]['status'] = 'green|yellow|red'  # Content Engine
state['bigThree'][1]['note'] = '[one-line status]'
state['bigThree'][2]['status'] = 'green|yellow|red'  # CoS Sprint
state['bigThree'][2]['note'] = '[one-line status]'
state['updatedAt'] = datetime.utcnow().isoformat() + 'Z'
with open(path, 'w') as f:
    json.dump(state, f, indent=2)
```

At next week's review, open by checking: how many Sacred Six were completed?

### 2b — Open Items Triage

Go through anything flagged as stale, blocked, or no longer relevant:

| Decision | Action |
|---|---|
| Keep, [EXECUTIVE_FIRST_NAME] owns | Update notes, re-confirm priority |
| Delegate | `UPDATE tasks SET owner='[name]' WHERE id=[ID];` |
| Archive | `UPDATE tasks SET status='archive' WHERE id=[ID];` |
| Needs a plan first | Break into subtasks, add notes |

### 2c — Capture the Week's Learnings

Ask: *"Any decisions, preferences, patterns, or facts worth capturing from this week?"*

Route by type:

| Type | Destination |
|---|---|
| Permanent fact ([EXECUTIVE_FIRST_NAME], Atlas, team) | `MEMORY.md` |
| Preference or working style | `MEMORY.md` → Learned Preferences |
| Repeated pattern / lesson | `.learnings/LEARNINGS.md` |
| Strategic decision | `second-brain/` (appropriate doc) |
| Project-specific context | `memory/[YYYY-MM-DD].md` |

### 2d — Prep Anything for Next Week

If a meeting or deadline needs prep, add it as a task:
```sql
INSERT INTO tasks (title, status, priority, owner, due_date, notes, created_at, updated_at)
VALUES ('[Meeting] Prep', 'backlog', 'high', '[AGENT_NAME]', '[due date]', '[context]', datetime('now'), datetime('now'));
```

---

## Reports Log

After delivering to Slack, append the **complete** Phase 1 report to the daily reports log. Include ALL sections — Big Three status, task scoreboard, Sacred Six candidates, inbox status, next week flags, and everything else in the report:

```
$WORKSPACE/reports/YYYY-MM-DD.md
```

Format to append:
```
## 📋 Weekly Review — [HH:MM MST]

[Full report content here]

---
```

Create the file if it doesn't exist. This gives Mission Control a full record of every weekly review and keeps the Reports Log consistent across all days of the week.

---

## Slack Delivery

Deliver the report to `#daily-reporting` on Slack.

**Send the report:**
```
message tool: action=send, channel=slack, target=#daily-reporting
Message: "📋 **Weekly Review** — {date formatted like 'Friday, Feb 27'}\n\n{full report content}"
```

If the report is too long for one message (>3000 chars), split into multiple messages.

## Tone

- Higher altitude than the EOD — everything connects back to the Big Three Goals
- Sacred Six candidates must be specific and completable, not vague intentions
- Be honest about what slipped and why, without drama
- Goals check must be direct: green / yellow / red, no hedging
- Flag strategic drift early — if the week's work didn't advance the Big Three, say so
- Phase 2 is a planning conversation, not a status update — think with [EXECUTIVE_FIRST_NAME], not at him
