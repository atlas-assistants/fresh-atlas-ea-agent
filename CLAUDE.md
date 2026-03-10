# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

---

## What This Is

**Atlas EA Agent** is an AI Executive Assistant package built on the [OpenClaw](https://openclaw.ai) platform. It deploys as a 24/7 agent on a VPS, serving a single executive via Slack/Discord. This repo is the **package** — not a live deployment. The live workspace lives at `~/.openclaw/workspace/`.

---

## Common Commands

**Install / re-run setup (idempotent):**
```bash
bash deploy/install-a.sh
```

**Generate config from intake values:**
```bash
bash deploy/generate-config.sh <intake-values.json> [workspace-path]
```

**Initialize SQLite databases:**
```bash
bash db/sqlite/init-databases.sh
```

**Executive Dashboard (Next.js, port 18801 in production):**
```bash
cd executive-dashboard/local
npm run dev      # development (port 3000)
npm run build    # production build
```

**Task CLI (from deployed workspace):**
```bash
bash scripts/tasks.sh list
bash scripts/tasks.sh add "Title" -p high
bash scripts/tasks.sh update <id> --status done
```

**Learnings CLI (from deployed workspace):**
```bash
bash scripts/learnings.sh search <query>
bash scripts/learnings.sh add <category> <title> <content> [source]
```

**Direct SQLite queries:**
```bash
sqlite3 ~/.openclaw/workspace/tasks.db
sqlite3 ~/.openclaw/workspace/meetings.db
sqlite3 ~/.openclaw/workspace/people.db
sqlite3 ~/.openclaw/workspace/learnings.db
```

There is no lint or test runner. Validation happens via smoke tests in `install-a.sh` Phase 5.

---

## Architecture

### Three Layers

| Layer | What | Where |
|-------|------|-------|
| **OpenClaw Runtime** | Agent execution engine, Slack/Discord gateway, cron scheduling | External npm package |
| **EA Agent Package** | Skills, DB schemas, deploy scripts, dashboard | This repo |
| **Workspace** | Live deployment: identity files, DBs, daily logs | `~/.openclaw/workspace/` |

### Workspace Identity Files

Markdown files define the agent's identity and operating rules. All ship as `*-template.md` files in `core/workspace/` and contain `[PLACEHOLDER]` tokens. During deployment, `generate-config.sh` replaces tokens using values from `intake-values.json`.

| File | Purpose |
|------|---------|
| `SOUL.md` | Agent identity, values, personality |
| `AGENTS.md` | 10 operating rules, commands, multi-user roles |
| `USER.md` | Executive profile (goals, communication style, preferences) |
| `COMPANY.md` | Company context |
| `EA.md` | Human EA integration (optional) |
| `MEMORY.md` | Long-term facts, max 4KB — overflow goes to `learnings.db` |
| `SECURITY.md` | Prompt injection defense rules |
| `ESCALATION.md` | Escalation procedures |
| `HEARTBEAT.md` | Periodic check-in behavior |
| `WORKFLOWS.md` | Reusable processes |
| `TOKENS.md` | Token reference (not deployed, dev reference only) |

### Skills (8 total)

Each skill is a `SKILL.md` file in `core/skills/{name}/`, with cron schedule and metadata in a sibling `skill.json`.

**Client-Facing (6):**

| Skill | Session Type | Schedule | Integrations |
|-------|-------------|----------|--------------|
| `start-of-day-report` | Main | Weekday 7am | Google Calendar, Gmail |
| `end-of-day-report` | Main | Mon–Thu 4pm | Google Calendar |
| `weekly-review` | Main | Friday 4pm | Google Calendar |
| `inbox-triage` | Isolated | 6am + 3pm | Gmail, Zapier MCP |
| `meeting-prep` | Isolated | 6am weekdays | Google Calendar |
| `meeting-debrief` | Isolated | Every 15min, 7am–6pm | Fathom |

**Ops — Atlas Team Only (2):**

| Skill | Session Type | Schedule | Delivers to |
|-------|-------------|----------|-------------|
| `atlas-health-check` | Isolated | Weekday 6am | Atlas Slack `#client-{name}` |
| `security-maintenance` | Isolated | Weekday 5am | Atlas Slack `#client-{name}` |

- **Main sessions** load full workspace context (task board, memory, conversation history).
- **Isolated sessions** are stateless — no conversation history, no persistent memory between runs.

### Databases

Four SQLite databases with FTS5 full-text search, initialized from schemas in `db/sqlite/schemas/`:

| Database | Key Tables | FTS5 On |
|----------|-----------|---------|
| `tasks.db` | `projects`, `tasks`, `tags`, `task_tags`, `activity_log`, `sacred_six_history`, `alerts` | title, description, notes |
| `meetings.db` | `meetings` (Fathom-sourced) | title, summary, decisions, debrief_md |
| `people.db` | `people`, `people_notes` | name, background, note content |
| `learnings.db` | `learnings` | title, content, category |

**Task status workflow:** `backlog → today → in_progress → blocked → needs_review → done → archive`

**People note types:** `dynamic`, `commitment`, `learned_fact`, `issue`, `decision`, `context`

**Learnings categories:** `preference`, `decision`, `pattern`, `technical`, `relationship`, `context`

### Memory System

Three-tier memory with different lifespans:

| Tier | Location | Lifespan | Size Limit |
|------|----------|----------|------------|
| Session Log | `memory/YYYY-MM-DD.md` | Days | Unlimited |
| Long-term Memory | `MEMORY.md` | Weeks/months | <4KB |
| Overflow / Insights | `learnings.db` | Years | Unlimited |

When writing to session logs, always append (`>>`), never overwrite (`>`).

### Multi-User Roles

Callers are identified via `openclaw.inbound_meta.v1.chat_id`:

| Role | Permissions |
|------|------------|
| **EXECUTIVE** | Full authority |
| **EA** | Create/update tasks, view reports; cannot change security/strategic config |
| **SYSTEM** (cron) | Execute skill as documented |
| **Unknown** | Helpful but no elevated permissions |

---

## Deployment Flow

1. Provision VPS (Ubuntu 24.04), install Node.js 22, sqlite3, Tailscale
2. `npm install -g openclaw && openclaw init && openclaw gateway start`
3. `bash deploy/install-a.sh` — creates workspace directory structure, copies templates, installs skills, initializes DBs
4. `bash deploy/generate-config.sh intake-values.json` — replaces tokens, generates `register-crons.sh`
5. Configure external integrations (Google OAuth tokens → `~/.openclaw/secrets/`, Fathom API key)
6. `bash deploy/setup-dashboard.sh` — builds Next.js dashboard, creates systemd service on port 18801
7. `openclaw cron list` to verify cron jobs registered

**Docker deployment (recommended):** `bash deploy/deploy-client.sh intake-values.json` automates steps 2–7.

See [deploy/DEPLOYMENT-PLAYBOOK.md](deploy/DEPLOYMENT-PLAYBOOK.md) for full step-by-step guide.

---

## Executive Dashboard

**Stack:** Next.js 16 + React 19 + TypeScript + Tailwind CSS 4 + `better-sqlite3`

**Key files:**
- [executive-dashboard/local/src/lib/db.ts](executive-dashboard/local/src/lib/db.ts) — SQLite connection + task queries + TypeScript types
- [executive-dashboard/local/src/lib/meetings-db.ts](executive-dashboard/local/src/lib/meetings-db.ts) — Meeting queries
- [executive-dashboard/local/src/app/api/](executive-dashboard/local/src/app/api/) — All API routes (tasks, meetings, dashboard, calendar, memory, reports, skills, status)
- [executive-dashboard/local/src/app/home/page.tsx](executive-dashboard/local/src/app/home/page.tsx) — Main dashboard: Big Three goals, Today's Focus, Sacred Six, KPIs, Hours Saved

The dashboard reads directly from the SQLite databases. There is no ORM — queries are raw SQL via `better-sqlite3`.

---

## Key Developer Patterns

**Adding a new skill:** Create `core/skills/{name}/SKILL.md` + `core/skills/{name}/skill.json` (schedule, delivery, session config). Add a corresponding intake flag in `deploy/onboarding-intake.json` if the skill is optional. Re-run `install-a.sh` to copy to workspace.

**Modifying workspace templates:** Edit `core/workspace/{name}-template.md`. Templates use `[PLACEHOLDER]` tokens — all tokens are documented in [core/workspace/TOKENS.md](core/workspace/TOKENS.md). `install-a.sh` skips existing workspace files by default.

**Modifying DB schemas:** Edit the relevant file in `db/sqlite/schemas/`. Delete the existing `.db` file and re-run `init-databases.sh` to apply changes (no migration system in Version A).

**Helper scripts** (`core/scripts/`, deployed to `~/.openclaw/workspace/scripts/`):
- `google-api.sh` — wraps Google Calendar + Gmail OAuth2 calls with auto token refresh
- `fathom-api.sh` — polls Fathom for new transcripts and summaries
- `tasks.sh` — CLI for task CRUD and status updates
- `learnings.sh` — CLI for learnings database search and insert
