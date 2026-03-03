---
name: morning-briefing
description: "Daily morning planning session. Presents [EXECUTIVE_FIRST_NAME]'s schedule, flagged emails, session recap, task priorities, and [AGENT_NAME]'s planned work. Interactive — align on priorities then update task board and session log. Triggers on 'morning briefing', 'daily briefing', 'brief me', 'start my day', 'what's on today'."
---

# Morning Briefing

[EXECUTIVE_FIRST_NAME]'s daily morning planning session. Present a structured briefing, align on priorities, then execute — update task board and log the plan.

This is an **interactive workflow.** Present the briefing, get [EXECUTIVE_FIRST_NAME]'s input, then take action.

## Phases

1. **Gather** — Pull schedule, emails, session recap, tasks
2. **Present** — Render briefing using template
3. **Align & Act** — Agree on [EXECUTIVE_FIRST_NAME]'s Top 3 and [AGENT_NAME]'s Top 3, update board + log
4. **Log** — Write plan to session log

---

## Phase 1: Gather Data

### 1. Today's Schedule
```bash
cd $WORKSPACE
./scripts/google-api.sh calendar | jq '.items[] | {summary, start: .start.dateTime, end: .end.dateTime, attendees: [.attendees[]?.email]}'
```
- List events with times and attendees
- Flag meetings that need prep (1:1s, external calls)
- Note gaps that could be used for deep work

### 2. Emails Needing Attention
Read today's morning inbox triage log:
```bash
cd $WORKSPACE
cat inbox-triage/$(TZ="${AGENT_TIMEZONE:-America/New_York}" date +%Y-%m-%d)-am.md 2>/dev/null
```
- If log exists: pull the `## Needs Attention` section directly — show each item with sender, subject, and reason
- If log is missing or empty: fall back to raw Gmail: `./scripts/google-api.sh gmail "label:0-Needs-Attention" 5` — show sender, subject, and recommended action
- If inbox is clean, note "Inbox clear — nothing needs attention"

### 3. Session Recap
Read yesterday's session log (`memory/YYYY-MM-DD.md`):
- Summarize what was worked on
- Surface any open items or unfinished work
- Note key decisions made
- If no log exists, note "No session log from yesterday"

### 4. Sacred Six Check
Query for this week's Sacred Six commitments:

```sql
SELECT t.id, t.title, t.status, t.priority, t.project_name
FROM tasks t
JOIN task_tags tt ON tt.task_id = t.id
JOIN tags g ON g.id = tt.tag_id AND g.name = 'sacred-six'
ORDER BY CASE t.status WHEN 'done' THEN 1 ELSE 0 END, t.priority;
```

- Count how many are done vs remaining
- Flag any that are blocked or overdue
- Note which Sacred Six tasks are realistic candidates for today

### 5. [EXECUTIVE_FIRST_NAME]'s Tasks
```bash
cd $WORKSPACE
./tasks list
./tasks due
```
- List up to 5 active tasks that are [EXECUTIVE_FIRST_NAME]'s responsibility or need his input
- Prioritize Sacred Six tasks first — these are committed for the week
- Recommend Top 3 to focus on today, with reasoning

### 6. [AGENT_NAME]'s Tasks
Review all active tasks owned by [AGENT_NAME]:
- Pick Top 3 things [AGENT_NAME] will work on today to best support [EXECUTIVE_FIRST_NAME]
- Prioritize: unblocking [EXECUTIVE_FIRST_NAME]'s work, advancing key projects, clearing needs_review items
- Include reasoning for each pick

---

## Phase 2: Present Briefing

Render using `references/briefing-template.md`. Present all 6 sections.

**End the briefing with:**
"Here's my recommended plan. Want to adjust anything before we lock it in?"

**Stop and wait for [EXECUTIVE_FIRST_NAME]'s response.** Do not proceed to Phase 3 until he responds.

---

## Phase 3: Align & Act

After [EXECUTIVE_FIRST_NAME] reviews and confirms (or adjusts):

1. **Finalize priorities** — Lock in [EXECUTIVE_FIRST_NAME]'s Top 3 and [AGENT_NAME]'s Top 3
2. **Update task board:**
   - Clear yesterday's stale `today` status first: `sqlite3 tasks.db "UPDATE tasks SET status = 'in_progress' WHERE status = 'today';"` (incomplete tasks from yesterday)
   - Move [EXECUTIVE_FIRST_NAME]'s Top 3 to `today` status: `./tasks update <id> --status today`
   - Move [AGENT_NAME]'s Top 3 to `today` status: `./tasks update <id> --status today`
   - Create new tasks if [EXECUTIVE_FIRST_NAME] adds items: `./tasks add "<title>" -p <priority> --project <id>`
   - Update any reprioritized tasks
3. **Summarize** the locked-in plan clearly

---

## Phase 4: Log & Transition

**Append** to today's session log (`memory/YYYY-MM-DD.md`) using `>>` or by reading existing content and writing combined text:

```
## Morning Briefing [HH:MM UTC]

**[EXECUTIVE_FIRST_NAME]'s Top 3:**
1. [task]
2. [task]
3. [task]

**[AGENT_NAME]'s Top 3:**
1. [task]
2. [task]
3. [task]

**Key decisions:** [any adjustments made]
**Open items:** [anything unresolved]
```

**Important:** Always append (>>), never overwrite (>).

Transition: "Plan is locked in. What do you want to tackle first?"

---

## Edge Cases

**Weekend (Saturday/Sunday):**
- Skip calendar and email
- Deliver session recap + task summary only
- Ask: "It's the weekend — want to plan ahead for Monday, or keep it light?"

**Empty task board:**
- Note it briefly, ask [EXECUTIVE_FIRST_NAME] what he wants to focus on

**No session log from yesterday:**
- Skip recap section, note "No session log from yesterday"

**Cron-triggered ([EXECUTIVE_FIRST_NAME] not yet active):**
- Run Phases 1-2, present the briefing
- Wait for [EXECUTIVE_FIRST_NAME] to engage before Phase 3
- Do not update task board until priorities are confirmed

**Google API token expired:**
- The helper script auto-refreshes tokens
- If refresh fails, note "Google API unavailable" and skip calendar/email sections

---

## Slack Delivery

Deliver the briefing to `#daily-reporting` on Slack.

**Send the briefing:**
```
Use the message tool: action=send, channel=slack, target=#daily-reporting
Message: "🌅 **Morning Briefing** — {date formatted like 'Friday, Feb 27'}\n\n{full briefing content}"
```

If the briefing is too long for one message (>3000 chars), split into multiple messages.

---

## Reports Log

After delivering to Discord, append the full briefing to the daily reports log:

```
$WORKSPACE/reports/YYYY-MM-DD.md
```

Format to append:
```
## 🌅 Morning Briefing — [HH:MM MST]

[Full briefing content here]

---
```

Create the file if it doesn't exist. This log is how the main session recovers context when [EXECUTIVE_FIRST_NAME] replies in #daily-reporting.
