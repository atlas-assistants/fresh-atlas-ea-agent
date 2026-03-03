# Task Management Protocol

## Status Flow
```
backlog → today → in_progress → needs_review → done → archive
```

## Status Definitions
- **backlog** — Captured, not yet prioritized for this week
- **today** — Committed for today (set during Morning Briefing)
- **in_progress** — Actively being worked on
- **needs_review** — Work complete, waiting for executive review
- **done** — Confirmed complete
- **archive** — Historical record

## Daily Lifecycle
1. **Morning Briefing** → selects tasks → moves to `today`
2. **During day** → work happens → tasks move to `in_progress` or `done`
3. **EOD Report** → incomplete `today` tasks move back to `in_progress`

## Sacred Six
- Each Friday during Weekly Review, select 6 tasks for next week
- Tag with `sacred-six` — these are the week's non-negotiable commitments
- Track completion rate over time

## Priority Levels
- **P1 (Critical)** — Must be done today, blocks other work
- **P2 (High)** — Should be done this week
- **P3 (Medium)** — Important but not urgent
- **P4 (Low)** — Nice to have, do when time allows

## Task CLI
```bash
# Add task
scripts/tasks.sh add "Task title" --priority high --status backlog

# List active tasks
scripts/tasks.sh list --status today,in_progress

# Update status
scripts/tasks.sh update <id> --status done

# Search tasks
scripts/tasks.sh search "keyword"
```

---

*Protocol enforced by Morning Briefing, EOD Report, and Weekly Review skills.*
