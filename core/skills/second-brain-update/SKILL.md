---
name: second-brain-update
description: "Weekly reconciliation of core workspace files and second brain. Reviews the week's accumulated context from databases, logs, and reports, then proposes updates to keep everything current. Runs Fridays after Weekly Review. Triggers on 'second brain update', 'refresh second brain', 'update core files'."
---

# Second Brain Update

Weekly reconciliation pass. Cross-reference what's accumulated in databases, logs, and reports against core files, then propose targeted updates to keep everything current.

This is a **propose-then-confirm** workflow. Generate proposed changes, deliver to [EXECUTIVE_FIRST_NAME] for review, then apply only what he approves.

---

## Phase 1: Audit & Propose

### Step 1 — Gather This Week's Context

**Daily logs:**
Read each daily log from this week:
```bash
cd $WORKSPACE
for f in memory/$(date -d "last monday" +%Y-%m-%d).md memory/$(date -d "last tuesday" +%Y-%m-%d).md memory/$(date -d "last wednesday" +%Y-%m-%d).md memory/$(date -d "last thursday" +%Y-%m-%d).md memory/$(date -d "today" +%Y-%m-%d).md; do
  [ -f "$f" ] && echo "=== $f ===" && cat "$f"
done
```

**People DB — this week's notes:**
```sql
SELECT p.name, pn.note_type, pn.content, pn.source, pn.created_at
FROM people_notes pn
JOIN people p ON p.id = pn.person_id
WHERE date(pn.created_at) >= date('now', '-6 days')
ORDER BY pn.created_at DESC;
```

**Meetings DB — this week's decisions and action items:**
```sql
SELECT title, meeting_type, decisions, action_items, date
FROM meetings
WHERE date(date) >= date('now', '-6 days')
ORDER BY date DESC;
```

**Learnings DB — recent additions:**
```sql
SELECT category, title, content, source, created_at
FROM learnings
WHERE date(created_at) >= date('now', '-6 days')
ORDER BY created_at DESC;
```

**Reports — this week's briefings:**
```bash
cd $WORKSPACE
for f in reports/$(date -d "last monday" +%Y-%m-%d).md reports/$(date -d "last tuesday" +%Y-%m-%d).md reports/$(date -d "last wednesday" +%Y-%m-%d).md reports/$(date -d "last thursday" +%Y-%m-%d).md reports/$(date -d "today" +%Y-%m-%d).md; do
  [ -f "$f" ] && echo "=== $f ===" && cat "$f"
done
```

**Task board activity:**
```sql
SELECT al.action, al.details, al.actor, al.created_at, t.title
FROM activity_log al
LEFT JOIN tasks t ON al.entity_id = t.id AND al.entity_type = 'task'
WHERE date(al.created_at) >= date('now', '-6 days')
ORDER BY al.created_at DESC
LIMIT 50;
```

### Step 2 — Read Current Core Files

Read each file and note its current state:

| File | Path |
|---|---|
| MEMORY.md | `$WORKSPACE/MEMORY.md` |
| USER.md | `$WORKSPACE/USER.md` |
| COMPANY.md | `$WORKSPACE/COMPANY.md` |
| AGENTS.md | `$WORKSPACE/AGENTS.md` |
| Team | `$WORKSPACE/second-brain/team.md` |
| Big Three Goals | `$WORKSPACE/second-brain/big-three-goals.md` |
| Brand Guidelines | `$WORKSPACE/second-brain/brand-guidelines.md` |
| Task Mgmt Protocol | `$WORKSPACE/second-brain/task-management-protocol.md` |

**Do NOT read or propose changes to SOUL.md** — identity is sacred. Only update on [EXECUTIVE_FIRST_NAME]'s explicit request.

### Step 3 — Identify Gaps

For each file, compare current content against this week's accumulated context. Look for:

- **Stale info** — facts that are no longer accurate
- **Missing info** — things learned this week not yet reflected
- **Redundancies** — duplicate entries or conflicting statements
- **Promotions** — learnings/patterns that have repeated enough to become permanent

Specific checks per file:

**MEMORY.md:**
- Any new persistent facts to add? (new cron IDs, new tools, new infra)
- Anything stale to remove or archive to learnings DB?
- Size check — if over 3.5KB, identify entries to archive
- Any section that hasn't been updated in 2+ weeks?

**USER.md:**
- New preferences expressed this week?
- Goals shifted? Challenges changed?
- Working style observations worth noting?

**COMPANY.md:**
- Business changes? New clients? Churn events?
- Strategy shifts from meetings?
- Team changes (hires, departures, role changes)?

**AGENTS.md:**
- New workflows or process changes?
- Updated rules or commands?
- Anything in the Learned Lessons section to add?

**second-brain/team.md:**
- Cross-ref with people.db notes from this week
- New relationship dynamics or role changes?
- Meeting patterns or communication preferences learned?

**second-brain/big-three-goals.md:**
- Progress updates from weekly review
- Milestone changes, new blockers, strategy pivots?

**second-brain/brand-guidelines.md:**
- Any brand decisions made this week?
- New assets, color changes, voice/tone refinements?

**second-brain/task-management-protocol.md:**
- Process changes (new statuses, new workflows)?
- Updated lifecycle steps?

### Step 4 — Compose Proposed Changes Report

Format the report as a clear, reviewable list of proposed changes:

```
📚 **Second Brain Update — Week of [Mon] – [Fri]**

---

**Summary:** [X] files reviewed, [Y] proposed changes

---

### MEMORY.md
**Current size:** [X]B / 4096B ([Y]%)

**Proposed additions:**
- [Section] → Add: "[new fact]"
  - *Source: [where this was learned]*

**Proposed removals (→ archive to learnings DB):**
- [Section] → Remove: "[stale entry]"
  - *Reason: [why it's stale or better suited for learnings]*

**No changes needed:** [if clean, say so]

---

### USER.md
[Same format — additions, removals, modifications]
[Or "No changes needed"]

---

### second-brain/team.md
[Same format]

---

[Continue for each file...]

---

**Files with no changes needed:** [list them]

---

*Reply to confirm all, or tell me which changes to apply/skip.*
```

### Step 5 — Deliver to [EXECUTIVE_FIRST_NAME]

Deliver the proposed changes report to [EXECUTIVE_FIRST_NAME]'s DM:

```
Use the message tool: action=send, channel=[PRIMARY_CHANNEL], target=[EXECUTIVE_CONTACT]
Message: [proposed changes report]
```

Split into multiple messages if over 2000 chars.

**Stop and wait for [EXECUTIVE_FIRST_NAME]'s response.** Do not apply any changes until confirmed.

---

## Phase 2: Apply Confirmed Changes

Triggered when [EXECUTIVE_FIRST_NAME] replies to the proposed changes report. He may:
- Confirm all → apply everything
- Confirm selectively → apply only specified changes
- Reject all → do nothing
- Request modifications → adjust then apply

### For each confirmed change:

**Additions:** Append or insert at the appropriate section.

**Removals from MEMORY.md → archive first:**
```bash
cd $WORKSPACE
scripts/learnings.sh add "<category>" "<title>" "<content>" "second-brain-update [date]"
```
Then remove from MEMORY.md.

**Modifications:** Edit the specific line/section.

### After applying all changes:

1. Log everything to today's session log:
```
## Second Brain Update [HH:MM UTC]
**Files updated:** [list]
**Changes applied:** [count]
**Archived to learnings DB:** [count]
**Skipped/rejected:** [list if any]
```

2. Confirm to [EXECUTIVE_FIRST_NAME]:
```
✅ Second Brain update complete:
- [X] files updated
- [Y] entries archived to learnings DB
- [Z] changes applied

[Brief summary of what changed]
```

---

## Edge Cases

**Nothing to update:**
- Report "All files current — no changes needed this week"
- Still log the audit to session log (so we know it ran)

**MEMORY.md over 4KB after additions:**
- Must archive entries before adding new ones
- Propose specific entries to archive with reasoning

**Uncertain changes:**
- If unsure whether something should be updated, flag it as "⚠️ Uncertain" in the report
- Let [EXECUTIVE_FIRST_NAME] decide

**[EXECUTIVE_FIRST_NAME] doesn't respond:**
- Changes expire after the weekend — don't apply stale proposals the following week
- Next week's run generates fresh proposals

---

## Schedule

- **When:** Fridays, after Weekly Review completes
- **Model:** Sonnet (read-heavy, straightforward analysis)
- **Delivery:** [EXECUTIVE_FIRST_NAME]'s DM
- **Cron timing:** ~5pm MST (midnight UTC) — gives time after 4pm Weekly Review

---

## Tone

- Librarian energy — organized, precise, no fluff
- Show your work — cite where each proposed change came from
- Conservative — when in doubt, flag for [EXECUTIVE_FIRST_NAME] rather than proposing a change
- Respect the hierarchy: SOUL.md is untouchable, MEMORY.md is curated, learnings DB is the overflow
