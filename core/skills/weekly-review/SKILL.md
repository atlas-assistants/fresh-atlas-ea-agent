---
name: weekly-review-and-planning
description: "Friday weekly review and planning session. Covers the week's accomplishments, goal alignment, open items triage, next week priorities, and learning capture. Triggers on 'weekly review', 'week in review', 'weekly planning', 'plan next week', 'weekly wrap', or runs automatically via cron on Fridays at 4pm [CLIENT_TZ_ABBREV]."
---

# Weekly Review & Planning

The most important 30 minutes of the week. Single-session workflow that runs entirely in the group DM. Generate the week-in-review, post it, then plan next week together — priorities, Sacred Six, triage, learnings.

This runs at a higher altitude than the EOD report. Connect dots, not just tasks. Ask harder questions. Make sure the week's work actually moved the needle on what matters.

**Delivery:** Group DM ([EXECUTIVE_FIRST_NAME] + [EA_FIRST_NAME] + [AGENT_NAME]) — post via message tool to `[GROUP_DM_CHANNEL_ID]`

**Important paths:**
- Task DB: `[WORKSPACE_ROOT]/tasks.db` (workspace root — NOT db/tasks.db)
- Reports log: `[WORKSPACE_ROOT]/reports/YYYY-MM-DD.md`
- Session log: `[WORKSPACE_ROOT]/memory/YYYY-MM-DD.md`
- Tasks CLI: `[WORKSPACE_ROOT]/tasks`

---

## Step 1: Gather Data

### 1a. Last Week's Sacred Six Scorecard

```sql
SELECT
  COUNT(*) as total,
  SUM(CASE WHEN t.status = 'done' THEN 1 ELSE 0 END) as completed,
  GROUP_CONCAT(t.title, ' | ') as tasks
FROM tasks t
JOIN task_tags tt ON t.id = tt.task_id
JOIN tags g ON g.id = tt.tag_id
WHERE g.name = 'sacred-six';
```

### 1b. Full Week Task Board

```bash
DB=[WORKSPACE_ROOT]/tasks.db
```

```sql
-- Completed this week
SELECT id, title, project_name, owner, updated_at
FROM tasks WHERE status = 'done' AND date(updated_at) >= date('now', 'localtime', '-6 days')
ORDER BY updated_at DESC;

-- Still in progress (note age)
SELECT id, title, priority, project_name, owner, notes, updated_at,
       CAST(julianday('now') - julianday(updated_at) AS INTEGER) AS days_stale
FROM tasks WHERE status = 'in_progress' ORDER BY days_stale DESC, priority;

-- Needs review
SELECT id, title, project_name, notes, updated_at FROM tasks WHERE status = 'needs_review';

-- Blocked
SELECT id, title, notes, updated_at FROM tasks WHERE status = 'blocked';

-- High priority backlog (candidates for next week)
SELECT id, title, project_name, due_date, priority
FROM tasks WHERE status = 'backlog' AND priority IN ('high', 'med')
ORDER BY priority, due_date NULLS LAST LIMIT 10;

-- Activity log this week
SELECT t.title, al.action, al.notes, al.created_at
FROM activity_log al JOIN tasks t ON al.task_id = t.id
WHERE date(al.created_at) >= date('now', 'localtime', '-6 days')
ORDER BY al.created_at DESC LIMIT 30;
```

### 1c. Week's Calendar + Next Week

```bash
cd [WORKSPACE_ROOT]
./scripts/google-api.sh calendar-range "[Monday ISO]" "[Saturday ISO]"
./scripts/google-api.sh calendar-range "[Next Monday ISO]" "[Next Saturday ISO]"
```

### 1d. Week's Daily Logs

Read each: `memory/YYYY-MM-DD.md` (Mon through Fri). Look for decisions, blockers, deprioritized items, patterns.

### 1e. Inbox

```bash
./scripts/google-api.sh gmail-needs-attention
```

---

## Step 2: Compose & Post Report

Format:

```
📋 **Weekly Review — Week of [Mon Date] – [Fri Date]**

**🏆 Last Week's Sacred Six** ({X}/6 completed)
- ✅/⭕ [task] — [landed / didn't land + why]

**✅ Week in Review**
*Completed:* [grouped by project if helpful]
*Key wins:* [1-3 things that moved the needle]
*What slipped:* [honest accounting]
*Time & focus:* [how the week actually went vs plan]

**🎯 Big Three Goals Check**
Read `second-brain/big-three-goals.md` for context.
1. **Hybrid EA + AI Offer** — 🟢/🟡/🔴 [what moved, what's next]
2. **Content Engine** — 🟢/🟡/🔴 [progress, what's stalled]
3. **CoS Agent Deployment** — 🟢/🟡/🔴 [build status, client-readiness]

**🔄 Open Items Triage**
- [#ID] [Title] — [status / age / recommendation]
- ⚠️ Stale > 5 days: recommend keep / delegate / archive
*Waiting on [EXECUTIVE_FIRST_NAME]:* [needs_review items]

**📅 Next Week Preview**
*Key meetings:* [flag prep needs, heavy days]
*Suggested focus blocks:* [day: area]
*Watch list:* [time-sensitive items]

**🏆 Next Week's Sacred Six — Candidates**
Propose 8-10, [EXECUTIVE_FIRST_NAME] picks 6:
1. [Candidate] — [goal it serves / rationale]
...

**📬 Inbox** [flagged items or "Clear"]

**⚡ [AGENT_NAME]'s Week**
*Completed:* [what I did]
*Next week:* [what I'm tackling]
*Need from [EXECUTIVE_FIRST_NAME]:* [decisions/input]
```

End with: *"Ready to plan next week. Reply with Sacred Six picks, adjustments, items to triage, or learnings to capture."*

**Post via message tool:**
```
message tool: action=send, channel=[PRIMARY_CHANNEL], target=[GROUP_DM_CHANNEL_ID]
```

Split if >3000 chars. After posting, reply NO_REPLY.

**STOP and wait for responses.**

---

## Step 3: Interactive Planning

When [EXECUTIVE_FIRST_NAME] or [EA_FIRST_NAME] replies, handle the planning conversation in the same session.

### 3a. Confirm the Sacred Six

[EXECUTIVE_FIRST_NAME] picks 6 from candidates. Once confirmed:

1. Ensure each is on the task board (add missing ones)
2. Clear old tags, apply new:
```sql
DELETE FROM task_tags WHERE tag_id = (SELECT id FROM tags WHERE name = 'sacred-six');
INSERT OR IGNORE INTO tags (name) VALUES ('sacred-six');
INSERT INTO task_tags (task_id, tag_id) SELECT [TASK_ID], id FROM tags WHERE name = 'sacred-six';
```
3. Record Sacred Six history:
```sql
INSERT INTO sacred_six_history (week_start, week_end, task_ids, task_titles, completed, total)
VALUES (date('now', 'weekday 1', '-7 days'), date('now', 'weekday 5'),
  '[IDs]', '[titles]',
  (SELECT COUNT(*) FROM tasks t JOIN task_tags tt ON t.id = tt.task_id JOIN tags g ON g.id = tt.tag_id WHERE g.name = 'sacred-six' AND t.status = 'done'), 6);
```

### 3b. Open Items Triage

| Decision | Action |
|---|---|
| Keep, [EXECUTIVE_FIRST_NAME] owns | Update notes, re-confirm priority |
| Delegate | Update owner |
| Archive | Set status='archive' |
| Needs a plan | Break into subtasks |

### 3c. Capture Learnings

| Type | Destination |
|---|---|
| Permanent fact | MEMORY.md |
| Preference | MEMORY.md |
| Pattern/lesson | learnings.db |
| Strategic decision | second-brain/ |
| One-off context | memory/YYYY-MM-DD.md |

### 3d. Prep for Next Week

Add prep tasks for upcoming meetings/deadlines.

---

## Step 4: Finalize & Log

After [EXECUTIVE_FIRST_NAME] confirms:

1. **Tag Sacred Six** in DB
2. **Update dashboard-state.json** with Big Three RAG status
3. **Write finalized report** to `reports/YYYY-MM-DD.md`:
   ```
   ## 📋 Weekly Review — [HH:MM [CLIENT_TZ_ABBREV]]
   [Full report with modifications]
   **Confirmed Sacred Six:** [list]
   **Modifications:** [changes or "None"]
   **Confirmed by [EXECUTIVE_FIRST_NAME] at:** [HH:MM [CLIENT_TZ_ABBREV]]
   ---
   ```
4. **Write weekly checkpoint** to `memory/YYYY-MM-DD.md`:
   ```
   ## Weekly Review Checkpoint [HH:MM [CLIENT_TZ_ABBREV]]
   **Week summary:** [2-3 sentences]
   **Big Three:** Hybrid=[RAG] | Content=[RAG] | CoS=[RAG]
   **Sacred Six completed:** [X/6 last week]
   **Next week's Sacred Six:** [list]
   ```
5. **Post confirmation** via message tool: "✅ Weekly review locked in. Sacred Six tagged, dashboard updated, report logged. Have a good weekend."

---

## Edge Cases

- **Light week:** Be honest, flag strategic drift if work didn't advance Big Three
- **Missing daily logs:** Note it, work from task board + calendar
- **Google API expired:** Skip those sections, note it

## Tone

- Higher altitude — connect everything to Big Three Goals
- Sacred Six candidates: specific and completable, not vague
- Honest about slippage, no drama
- Goals check: green/yellow/red, no hedging
- Planning conversation: think WITH [EXECUTIVE_FIRST_NAME], not AT him

## Trigger

Triggered by inter-session message from main session (relayed from Weekly Review cron). Can also be triggered manually by saying "weekly review", "plan next week", etc.

## Cron

```
Schedule: 0 23 * * 5 (UTC) = 4:00 PM [CLIENT_TZ_ABBREV] Friday
Cron → main session → sessions_send to group DM session
```
