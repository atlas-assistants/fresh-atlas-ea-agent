# Atlas EA Agent — Skill Catalog

> Every skill in the package: what it does, when it runs, and what it needs.
> Architecture v2 — markdown-first workspace with brain/ knowledge vault + memory/ working memory.

*Last updated: 2026-03-15*

---

## Client-Facing Skills (7)

### 1. Start of Day Report (SOD)
- **Purpose:** Daily planning briefing — today's calendar, flagged emails, task priorities, planned work
- **Session:** Main (full context access)
- **lightContext:** No
- **Model Tier:** Premium
- **Schedule:** Weekday mornings (default 7am local)
- **Delivers to:** Executive DM (via relay)
- **Integrations:** Google Calendar, Google Gmail
- **Files:** `skills/start-of-day-report/SKILL.md`
- **Writes:** `brain/reports/daily/YYYY-MM-DD.md`, updates task statuses to "today"

### 2. End of Day Report (EOD)
- **Purpose:** Daily wrap-up — accomplishments, incomplete items, tomorrow's priorities
- **Session:** Main (full context access)
- **lightContext:** No
- **Model Tier:** Premium
- **Schedule:** Mon-Thu evenings (default 4pm local)
- **Delivers to:** Executive DM (via relay)
- **Integrations:** Google Calendar
- **Files:** `skills/end-of-day-report/SKILL.md`
- **Writes:** `brain/reports/daily/YYYY-MM-DD.md`, moves incomplete tasks back to backlog

### 3. Weekly Review & Planning
- **Purpose:** Week in review — accomplishments, goal alignment, Sacred Six for next week
- **Session:** Main (full context access)
- **lightContext:** No
- **Model Tier:** Premium
- **Schedule:** Friday evening (default 4pm local)
- **Delivers to:** Executive DM (via relay)
- **Integrations:** Google Calendar
- **Files:** `skills/weekly-review/SKILL.md`
- **Writes:** `brain/reports/weekly/YYYY-MM-DD.md`, updates Big Three goals, sets Sacred Six

### 4. Inbox Triage
- **Purpose:** Classify and label emails — surface what needs attention, handle what's routine
- **Session:** Isolated
- **lightContext:** Yes
- **Model Tier:** Standard
- **Schedule:** AM (default 8am) + PM (default 1pm), weekdays
- **Delivers to:** None (feeds into SOD/EOD)
- **Integrations:** Google Gmail, Zapier MCP (for auto-labeling)
- **Files:** `skills/inbox-triage/SKILL.md`
- **Note:** Runs with stripped bootstrap context; SKILL.md is self-contained

### 5. Meeting Prep
- **Purpose:** Generate prep briefs for tomorrow's meetings — attendee context, agenda, talking points
- **Session:** Main (full context access)
- **lightContext:** No
- **Model Tier:** Standard
- **Schedule:** Weekday afternoons (default 3pm local)
- **Delivers to:** Executive DM (via relay)
- **Integrations:** Google Calendar
- **Files:** `skills/meeting-prep/SKILL.md`
- **Writes:** `brain/meetings/prep/` (prep brief markdown files)

### 6. Meeting Debrief
- **Purpose:** Auto-generate structured debriefs from meeting transcripts — decisions, action items, follow-ups
- **Session:** Main (full context access)
- **lightContext:** No
- **Model Tier:** Standard
- **Schedule:** Every 15 minutes during business hours (default 7am-6pm weekdays)
- **Delivers to:** Executive DM (via relay)
- **Integrations:** Fathom API
- **Files:** `skills/meeting-debrief/SKILL.md`
- **Writes:** `brain/meetings/debriefs/` (debrief markdown files, indexed by QMD), `memory/people/` (attendee notes)
- **Note:** Disabled by default — requires Fathom subscription

### 7. Knowledge Audit
- **Purpose:** Weekly audit of workspace files and brain/ vault — reviews accumulated context, proposes updates to keep core files current, archives old daily logs and meeting debriefs
- **Session:** Main (full context access)
- **lightContext:** No
- **Model Tier:** Standard
- **Schedule:** Friday evening (default 5pm local — after Weekly Review)
- **Delivers to:** Executive DM (via relay)
- **Integrations:** None (audits workspace internals)
- **Files:** `skills/knowledge-audit/SKILL.md`
- **Writes:** Updates to `brain/knowledge/` files, `memory/` topic files; archives old `memory/YYYY-MM-DD.md` logs and `brain/meetings/debriefs/` files to `brain/archive/`
- **Note:** New in v2. Ensures brain/ vault and memory/ scaffold stay current as information accumulates.

## Ops Skills (2) — Atlas Team Only

### 8. Atlas Health Check
- **Purpose:** Daily operational health report — cron status, database health, memory usage, workspace integrity
- **Session:** Isolated
- **lightContext:** Yes
- **Model Tier:** Standard
- **Schedule:** Daily mornings (default 6am local — before client-facing skills)
- **Delivers to:** Atlas monitoring Slack (`#client-{name}` channel)
- **Integrations:** None (inspects agent internals)
- **Files:** `skills/atlas-health-check/SKILL.md`
- **Note:** Requires `ATLAS_SLACK_CHANNEL_ID` in intake. Skipped if not set.

### 9. Security Audit
- **Purpose:** Daily security checks — secrets permissions, credential exposure scan, gateway auth, deny list, injection detection, database integrity
- **Session:** Isolated
- **lightContext:** Yes
- **Model Tier:** Standard
- **Schedule:** Daily mornings (default 5am local — before health check)
- **Delivers to:** Atlas monitoring Slack (`#client-{name}` channel)
- **Integrations:** None (inspects agent internals)
- **Files:** `skills/security-maintenance/SKILL.md`
- **Note:** Requires `ATLAS_SLACK_CHANNEL_ID` in intake. Skipped if not set.

---

## Integration Matrix

| Skill | Google Calendar | Google Gmail | Fathom | Zapier MCP |
|-------|:-:|:-:|:-:|:-:|
| Start of Day Report | Required | Required | -- | -- |
| End of Day Report | Required | -- | -- | -- |
| Weekly Review | Required | -- | -- | -- |
| Inbox Triage | -- | Required | -- | Optional |
| Meeting Prep | Required | -- | -- | -- |
| Meeting Debrief | -- | -- | Required | -- |
| Knowledge Audit | -- | -- | -- | -- |

**Minimum viable setup:** Google Calendar + Gmail → enables 5 of 7 client-facing skills
**Full setup:** All integrations → enables all 7 client-facing skills
**Ops skills:** Atlas Health Check + Security Audit require only `ATLAS_SLACK_CHANNEL_ID` (no external integrations)
**Knowledge Audit:** No external integrations — operates purely on workspace files

---

## Session Architecture

| Session Type | Jobs | Why |
|-------------|------|-----|
| **Main** | SOD, EOD, Weekly Review, Meeting Prep, Meeting Debrief, Knowledge Audit | Need full context: task board, brain/ vault, memory/, conversations. Can update shared state. |
| **Isolated** | Inbox Triage, Atlas Health Check, Security Audit | Execution-only: do a job, report results. No planning context needed. |

**Main session** jobs use `systemEvent` payload — the agent processes them with full workspace context and delivers via the message tool.

**Isolated session** jobs use `agentTurn` payload — fresh session, reads the skill file, executes, returns output. Delivery via `announce` or `none`.

**lightContext** (in skill.json): When `true`, the skill runs with stripped bootstrap context — only SKILL.md is primary context, with on-demand file reads. Currently applies to: inbox-triage, security-maintenance, atlas-health-check.

---

## Write Targets (v2)

All skills write to the v2 markdown-first directory structure:

| Write Target | Used By | Indexed |
|-------------|---------|---------|
| `brain/reports/daily/` | SOD, EOD | QMD (via extraPaths) |
| `brain/reports/weekly/` | Weekly Review | QMD (via extraPaths) |
| `brain/meetings/prep/` | Meeting Prep | QMD (via extraPaths) |
| `brain/meetings/debriefs/` | Meeting Debrief | QMD (via extraPaths) |
| `brain/knowledge/` | Knowledge Audit | QMD (via extraPaths) |
| `brain/archive/` | Knowledge Audit | QMD (via extraPaths) |
| `memory/people/` | Meeting Debrief | QMD (auto-indexed) |
| `memory/decisions.md` | Knowledge Audit | QMD (auto-indexed) |
| `memory/patterns.md` | Knowledge Audit | QMD (auto-indexed) |
| `tasks.db` | SOD, EOD, Weekly Review | Direct SQL |

No skills write to retired databases (meetings.db, people.db, learnings.db).

---

## Cron Schedule Template (UTC-7 / MST Example)

```
05:00  Security Audit (isolated, lightContext → Atlas Slack)
06:00  Atlas Health Check (isolated, lightContext → Atlas Slack)
08:00  Inbox Triage AM (isolated, lightContext)
07:00  START OF DAY REPORT (main) ← has triage + prep results
...
*/15   Meeting Debrief (main, 7am-6pm — if Fathom enabled)
13:00  Inbox Triage PM (isolated, lightContext)
15:00  Meeting Prep (main)
16:00  END OF DAY REPORT (main, Mon-Thu)
16:00  WEEKLY REVIEW (main, Friday only)
17:00  KNOWLEDGE AUDIT (main, Friday only — after Weekly Review)
```

All times are in local time. `EXECUTIVE_TIMEZONE_IANA` in intake handles DST conversion automatically.

Schedule source: `core/cron/cron-manifest.json` (central definition) → `generate-config.sh` → `register-crons.sh` (generated per client).
