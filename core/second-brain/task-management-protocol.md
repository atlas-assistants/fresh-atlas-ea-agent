# Task Management Protocol

> How tasks flow between Colin, Kai, and AI agents. This is the operating standard for all task work.

---

## Task Lifecycle

```
Backlog → In Progress → Needs Review → Done
                ↓                         
             Blocked                   Archive
```

| Status | Meaning |
|--------|---------|
| **Backlog** | Task exists, not yet started |
| **In Progress** | Plan aligned, actively being worked on |
| **Blocked** | Can't proceed — blocker documented in task notes |
| **Needs Review** | Work complete, awaiting reviewer sign-off with summary |
| **Done** | Reviewer confirmed, closed |
| **Archive** | Cancelled or no longer relevant |

---

## Task Properties

Every task should have:
- **Title** — Clear, action-oriented
- **Priority** — P1 (urgent), P2 (important), P3 (normal), P4 (low)
- **Owner** — Who's responsible for delivery
- **Project** — Which project it belongs to
- **Description** — What needs to be done (filled when task is created)
- **Notes** — Living doc: plan, progress updates, completion summary

---

## Workflow: Colin → Kai

1. **Colin assigns task** → Kai adds to board as **Backlog**
2. **Plan & align** → Kai drafts a plan, adds to task notes, discusses with Colin
3. **Plan approved** → Kai moves to **In Progress**, begins work
4. **Work complete** → Kai moves to **Needs Review**, shares completion summary
5. **Colin reviews** → Confirms done or requests changes
6. **Confirmed** → Kai moves to **Done**

### Rules for Kai
- Never skip to Done — always go through Needs Review
- Always document the plan in task notes before starting
- Always share a completion summary when moving to Needs Review
- If blocked, document the blocker and surface it proactively
- Provide progress updates on long-running tasks

---

## Workflow: Kai → AI Agents

When Kai delegates to sub-agents:

1. **Kai creates task** → Assigns to agent, status **Backlog**
2. **Kai briefs agent** → Provides context, acceptance criteria, adds plan to notes
3. **Agent works** → Status **In Progress**
4. **Agent completes** → Moves to **Needs Review** with output
5. **Kai reviews** → Validates quality and completeness
6. **If good** → Kai moves to **Done** (or escalates to Colin if Colin's input needed)
7. **If not good** → Kai sends back with feedback, agent revises

### Escalation to Colin
Kai only escalates to Colin when:
- Task requires Colin's specific decision or approval
- Output has strategic implications
- Agent work touches external-facing content or communications
- Kai is unsure about quality or direction

Everything else, Kai reviews and closes independently.

---

## Workflow: Colin → AI Agents (via Kai)

Colin never assigns directly to agents. The flow is always:

```
Colin → Kai → Agent → Kai → Colin (if needed)
```

Kai is the single point of accountability. This ensures:
- Quality control before anything reaches Colin
- Consistent task tracking and documentation
- Colin's time is protected from agent noise

---

## Comments

Use task comments for handoff notes, review feedback, and status updates. Comments are threaded and attributed to the author (from auth session or CLI).

- When moving to **Needs Review**, add a completion summary as a **comment** (not in notes)
- Use comments for back-and-forth discussion on a task between Colin, Lamya, and Kai
- Comments are visible in the task detail sheet and via `tasks.sh show <id>`
- CLI: `tasks.sh comment <id> "message"` — adds comment with actor from `$TASK_ACTOR` env or "CLI"

---

## Checklists

For multi-step tasks, create a checklist before starting. Update progress as you work.

- Checklist progress is visible on the Kanban card (e.g., "3/5")
- The task detail sheet shows interactive checkboxes — click to toggle without editing
- In edit mode, add/remove/reorder checklist items
- CLI: `tasks.sh checklist <id> add "item"` and `tasks.sh checklist <id> toggle <index>`

---

## Due Dates

Always set due dates for P1 and P2 tasks.

- **Overdue tasks** surface in the Needs Attention section of the dashboard and show **red badges** on the Kanban board
- **Due today** tasks show **amber badges**
- **Future** due dates show gray with the date
- The home dashboard shows an "Overdue" subsection in Needs Attention

---

## Blocked Tasks

When a task is blocked:
1. Move to **Blocked** status immediately
2. Set the **blocked_by** reference to the blocking task and fill in **blocked_reason** so the dashboard shows the dependency chain
3. Document in task notes: what's blocking, who can unblock, and what's needed
4. Surface to Colin in the next briefing or proactively if urgent
5. Check blocked tasks daily — don't let them rot

---

## Auto-Archive

Tasks in **done** status auto-archive after 7 days. This runs daily as part of the security-maintenance skill.

---

## Task Hygiene

- **Daily:** Review active tasks, update statuses, surface blockers
- **Weekly:** Review backlog, reprioritize, archive stale tasks
- **Per session:** Check task board at session start, update before session end
- **No orphan tasks:** Every task has an owner and a project
- **No stale In Progress:** If something's been in progress for 3+ days with no update, flag it

---

## Priority Definitions

| Priority | Meaning | Response Time |
|----------|---------|---------------|
| **P1** | Urgent + important — do now | Same day |
| **P2** | Important — do this week | Within 2-3 days |
| **P3** | Normal — do when capacity allows | Within 1-2 weeks |
| **P4** | Low — nice to have | When convenient |

---

## Template: Task Notes Structure

```
## Plan
- [What we're going to do]
- [How we're going to do it]
- [Acceptance criteria]

## Progress
- [Date]: [Update]

## Completion Summary
- [What was done]
- [What was deferred]
- [Any follow-ups needed]
```

---

*This protocol applies to all task work across the team. When onboarding new agents, share this document as part of their operating context.*
