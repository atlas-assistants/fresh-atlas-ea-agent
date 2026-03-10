# Atlas EA Agent — Skill Catalog

> Every skill in the package: what it does, when it runs, and what it needs.

*Last updated: 2026-03-09*

---

## Client-Facing Skills (6)

### 1. Start of Day Report (SOD)
- **Purpose:** Daily planning briefing — today's calendar, flagged emails, task priorities, planned work
- **Session:** Main (full context access)
- **Model Tier:** Premium
- **Schedule:** Weekday mornings (default 7am local)
- **Delivers to:** Reporting channel (via message tool)
- **Integrations:** Google Calendar, Google Gmail
- **Files:** `skills/start-of-day-report/SKILL.md`
- **Writes:** `reports/YYYY-MM-DD.md`, updates task statuses to "today"

### 2. End of Day Report (EOD)
- **Purpose:** Daily wrap-up — accomplishments, incomplete items, tomorrow's priorities
- **Session:** Main (full context access)
- **Model Tier:** Premium
- **Schedule:** Mon-Thu evenings (default 4pm local)
- **Delivers to:** Reporting channel (via message tool)
- **Integrations:** Google Calendar
- **Files:** `skills/end-of-day-report/SKILL.md`
- **Writes:** `reports/YYYY-MM-DD.md`, moves incomplete tasks back to backlog

### 3. Weekly Review & Planning
- **Purpose:** Week in review — accomplishments, goal alignment, Sacred Six for next week
- **Session:** Main (full context access)
- **Model Tier:** Premium
- **Schedule:** Friday evening (default 4pm local)
- **Delivers to:** Executive DM (via message tool)
- **Integrations:** Google Calendar
- **Files:** `skills/weekly-review/SKILL.md`
- **Writes:** `reports/YYYY-MM-DD.md`, updates Big Three goals, sets Sacred Six

### 4. Inbox Triage
- **Purpose:** Classify and label emails — surface what needs attention, handle what's routine
- **Session:** Isolated
- **Model Tier:** Standard
- **Schedule:** AM (before SOD) + PM (before EOD), weekdays
- **Delivers to:** None (feeds into SOD/EOD)
- **Integrations:** Google Gmail, Zapier MCP (for auto-labeling)
- **Files:** `skills/inbox-triage/SKILL.md`
- **Writes:** Triage results to `reports/inbox/YYYY-MM-DD.md`

### 5. Meeting Prep
- **Purpose:** Generate prep briefs for today's meetings — attendee context, agenda, talking points
- **Session:** Isolated
- **Model Tier:** Standard
- **Schedule:** Weekday mornings (same time as AM triage)
- **Delivers to:** Meeting prep channel (via announce)
- **Integrations:** Google Calendar
- **Files:** `skills/meeting-prep/SKILL.md`

### 6. Meeting Debrief
- **Purpose:** Auto-generate structured debriefs from meeting transcripts — decisions, action items, follow-ups
- **Session:** Isolated
- **Model Tier:** Standard
- **Schedule:** Every 15 minutes during business hours
- **Delivers to:** Meeting debriefs channel (via announce)
- **Integrations:** Fathom API
- **Files:** `skills/meeting-debrief/SKILL.md`
- **Writes:** `db/meetings.db` (debrief records), `db/people.db` (attendee notes)
- **Note:** Disabled by default — requires Fathom subscription

## Ops Skills (2) — Atlas Team Only

### 7. Atlas Health Check
- **Purpose:** Daily operational health report — cron status, database health, memory usage, workspace integrity
- **Session:** Isolated
- **Model Tier:** Standard
- **Schedule:** Weekday mornings (default 6am local — before client-facing skills)
- **Delivers to:** Atlas monitoring Slack (`#client-{name}` channel)
- **Integrations:** None (inspects agent internals)
- **Files:** `skills/atlas-health-check/SKILL.md`
- **Note:** Requires `ATLAS_SLACK_CHANNEL_ID` in intake. Skipped if not set.

### 8. Security Audit
- **Purpose:** Daily security checks — secrets permissions, credential exposure scan, gateway auth, deny list, injection detection, database integrity
- **Session:** Isolated
- **Model Tier:** Standard
- **Schedule:** Weekday mornings (default 5am local — before health check)
- **Delivers to:** Atlas monitoring Slack (`#client-{name}` channel)
- **Integrations:** None (inspects agent internals)
- **Files:** `skills/security-maintenance/SKILL.md`
- **Note:** Requires `ATLAS_SLACK_CHANNEL_ID` in intake. Skipped if not set.

> **Future skills (not yet in template):** Second Brain Update (weekly workspace reconciliation).

---

## Integration Matrix

| Skill | Google Calendar | Google Gmail | Fathom | Zapier MCP |
|-------|:-:|:-:|:-:|:-:|
| Start of Day Report | ✅ Required | ✅ Required | — | — |
| End of Day Report | ✅ Required | — | — | — |
| Weekly Review | ✅ Required | — | — | — |
| Inbox Triage | — | ✅ Required | — | ⚡ Optional |
| Meeting Prep | ✅ Required | — | — | — |
| Meeting Debrief | — | — | ✅ Required | — |
**Minimum viable setup:** Google Calendar + Gmail → enables 5 of 6 client-facing skills
**Full setup:** All integrations → enables all 6 client-facing skills
**Ops skills:** Atlas Health Check + Security Audit require only `ATLAS_SLACK_CHANNEL_ID` (no external integrations)

---

## Session Architecture

| Session Type | Jobs | Why |
|-------------|------|-----|
| **Main** | SOD, EOD, Weekly Review | Need full context: task board, memory, conversations. Can update shared state. |
| **Isolated** | Triage, Prep, Debrief | Execution-only: do a job, report results. No planning context needed. |

**Main session** jobs use `systemEvent` payload — the agent processes them with full workspace context and delivers via the message tool.

**Isolated session** jobs use `agentTurn` payload — fresh session, reads the skill file, executes, returns output. Delivery via `announce` or `none`.

---

## Cron Schedule Template (UTC-7 / MST Example)

```
06:00  Inbox Triage AM (isolated)
06:00  Meeting Prep (isolated)
06:30  Daily News* (isolated, not in EA package)
07:00  START OF DAY REPORT (main) ← has triage + prep results
...
15:00  Inbox Triage PM (isolated)
16:00  END OF DAY REPORT (main, Mon-Thu)
16:00  WEEKLY REVIEW (main, Friday only)
```

All times are in local time. `EXECUTIVE_TIMEZONE_IANA` in intake handles DST conversion automatically.
