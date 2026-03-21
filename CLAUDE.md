# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

---

## What This Is

**Atlas EA Agent** is an AI Executive Assistant package built on the [OpenClaw](https://docs.openclaw.ai) platform. It deploys as a Docker container on an Atlas-managed VPS, serving a single executive via Slack/Telegram/WhatsApp/Discord.

This repo is the **package** (templates, skills, deploy scripts, dashboard source). Each client gets a personalized deployment at `~/clients/<client-first>-<client-last>-<agent-name>/` on the deployment VPS.

**Architecture version: v2** — markdown-first workspace with brain/ knowledge vault + memory/ working memory. Only tasks.db + auth.db remain as databases.

---

## Deployment Operations

### Full Deployment (recommended)

```bash
cd ~/atlas-ea-agent

# Deploy a client agent (auto-assigns ports, creates ~/clients/<client-first>-<client-last>-<agent-name>/)
sg docker -c "bash deploy/deploy-client.sh path/to/intake-values.json"

# Options:
#   --image <tag>          Pin image version (default: ghcr.io/openclaw/openclaw:latest)
#   --gateway-port <port>  Override auto-assigned port
#   --base-dir <path>      Client dir location (default: ~/clients)
#   --skip-dashboard       Skip dashboard instructions
```

### What `deploy-client.sh` Does (10 phases)

| Phase | What | Automated? |
|-------|------|------------|
| 1 | Parse intake JSON, validate | Yes |
| 2 | Create `~/clients/<name>/`, generate `docker-compose.yml` + `.env` | Yes |
| 3 | Pull image, `openclaw setup`, merge config defaults (security + features), patch gateway | Yes |
| 4 | Overlay template (`install-a.sh --force`) — identity, skills, brain/, memory/, cron-manifest, DBs, dashboard | Yes |
| 5 | Personalize (`generate-config.sh`) — 32+ token replacements, `register-crons.sh`, dashboard state | Yes |
| 5b | Write Google OAuth credentials to container secrets (if present in intake) | Yes |
| 6 | Start container + health check (up to 60s) | Yes |
| 7 | Model configuration (API key) | Interactive (manual if no TTY) |
| 8 | Cron registration (`register-crons.sh` inside container) | Yes |
| 9 | Channel adapter setup | Manual (prints instructions) |
| 10 | Dashboard setup | Manual (prints `setup-dashboard.sh` command) |

### Post-Deploy Manual Steps

After `deploy-client.sh` finishes, complete these manually:

```bash
cd ~/clients/<agent-name>

# 1. Configure model (if skipped during deploy)
sg docker -c "docker compose run --rm openclaw-cli configure"
sg docker -c "docker compose restart openclaw-gateway"

# 2. Add channel adapter
sg docker -c "docker compose run --rm openclaw-cli channels add --channel slack"
# Enter bot token + app token when prompted
sg docker -c "docker compose restart openclaw-gateway"

# 3. Set up dashboard
bash ~/atlas-ea-agent/deploy/setup-dashboard.sh <agent-name> \
  ~/clients/<client-first>-<client-last>-<agent-name>/openclaw-home/.openclaw/workspace \
  <dashboard-port>
```

### Container Management

```bash
cd ~/clients/<agent-name>

# Status
sg docker -c "docker compose ps"

# Logs
sg docker -c "docker compose logs -f"
sg docker -c "docker compose logs --tail 50 openclaw-gateway"

# Restart
sg docker -c "docker compose restart openclaw-gateway"

# Stop / Start
sg docker -c "docker compose down"
sg docker -c "docker compose up -d"

# Upgrade OpenClaw image
sg docker -c "docker compose pull"
sg docker -c "docker compose up -d"

# Connect TUI (token in .env: grep CLIENT_GATEWAY_TOKEN .env)
sg docker -c "docker compose run --rm openclaw-cli tui --token <gateway-token>"

# Configure model
sg docker -c "docker compose run --rm openclaw-cli configure"

# Add channel
sg docker -c "docker compose run --rm openclaw-cli channels add --channel <type>"

# Cron jobs
sg docker -c "docker compose exec openclaw-gateway openclaw cron list"
sg docker -c "docker compose exec openclaw-gateway openclaw cron run <job-id>"
sg docker -c "docker compose exec -T openclaw-gateway bash /home/node/.openclaw/workspace/register-crons.sh"

# View workspace files
sg docker -c "docker compose exec openclaw-gateway cat /home/node/.openclaw/workspace/SOUL.md"

# View brain/ vault
sg docker -c "docker compose exec openclaw-gateway ls /home/node/.openclaw/workspace/brain/knowledge/"

# Cleanup (DESTRUCTIVE)
sg docker -c "docker compose down"
sg docker -c "docker run --rm -v $(pwd)/openclaw-home/.openclaw:/data alpine sh -c 'rm -rf /data/*'"
rm -rf ~/clients/<agent-name>
```

### Port Allocation

| Agent # | Gateway | Bridge | Dashboard |
|---------|---------|--------|-----------|
| 1 | 19100 | 19101 | 19102 |
| 2 | 19110 | 19111 | 19112 |
| 3 | 19120 | 19121 | 19122 |
| N | 19100+(N-1)*10 | +1 | +2 |

`deploy-client.sh` auto-assigns by scanning existing `~/clients/*/.env` files. Override with `--gateway-port`.

### Client Directory Structure

```
~/clients/<client-first>-<client-last>-<agent-name>/
├── .env                          # Docker env (ports, tokens, image)
├── docker-compose.yml            # Two services: openclaw-gateway + openclaw-cli
└── openclaw-home/.openclaw/
    ├── openclaw.json             # OpenClaw config (gateway, agents, tools, hooks)
    └── workspace/
        ├── SOUL.md               # Agent identity
        ├── AGENTS.md             # Operating rules, multi-user roles
        ├── USER.md               # Executive profile
        ├── MEMORY.md             # Memory routing doc + pointers
        ├── IDENTITY.md           # Agent name + emoji
        ├── HEARTBEAT.md          # Periodic check-in behavior
        ├── TOOLS.md              # Tool setup
        ├── brain/                # Obsidian-style knowledge vault (indexed by QMD)
        │   ├── index.md          # Brain routing doc
        │   ├── knowledge/        # Reference docs (company, ea, security, workflows, etc.)
        │   ├── projects/         # Project plans (projects.md routing file)
        │   ├── reports/          # SOD/EOD/weekly reports
        │   │   ├── daily/
        │   │   └── weekly/
        │   ├── meetings/         # Meeting artifacts
        │   │   ├── prep/
        │   │   └── debriefs/     # Markdown debrief files (replaces meetings.db)
        │   └── archive/          # Completed items
        ├── memory/               # Working memory
        │   ├── YYYY-MM-DD.md     # Daily session logs
        │   ├── decisions.md      # Key decisions with reasoning
        │   ├── patterns.md       # Confirmed workflows, conventions
        │   ├── corrections.md    # Mistakes + correct approach
        │   ├── people/           # One file per person (replaces people.db)
        │   └── archive/          # Old daily logs
        ├── skills/               # 9 skill directories (SKILL.md + skill.json each)
        ├── scripts/              # Helper scripts (google-api.sh, tasks.sh, etc.)
        ├── db/                   # SQLite databases (tasks.db, auth.db)
        ├── cron-manifest.json    # Central schedule definition
        ├── executive-dashboard/  # Next.js dashboard source
        ├── reports/              # SOD/EOD state files
        ├── security-logs/        # Daily security audit logs
        └── config/               # Configuration files
```

### Resource Usage Per Agent

| Metric | Value |
|--------|-------|
| RAM | ~350-380MB idle |
| CPU | ~0.01% idle |
| Disk | ~800MB |
| Ports | 3 (gateway, bridge, dashboard) |

**VPS capacity:** ~12-15 agents per 8GB VPS (RAM is the bottleneck).

---

## VPS Infrastructure

### Prerequisites (one-time per VPS)

- Ubuntu 24.04 LTS, Node.js 22, Docker, Caddy, Tailscale, jq, sqlite3
- `deploy` user with `sudo` + `docker` groups
- `atlas-ea-agent` repo cloned to `~/atlas-ea-agent`

### Caddy (Dashboard Reverse Proxy)

Each client dashboard gets a subdomain with auto-SSL via Let's Encrypt.

**Config:** `/etc/caddy/Caddyfile`
```
{
    default_bind <vps-public-ip>
}
import /etc/caddy/clients/*.caddy
```

**Per-client:** `/etc/caddy/clients/<agent-name>.caddy` (auto-generated by `setup-dashboard.sh`)
```
<agent-name>.atlas-dashboards.com {
    reverse_proxy localhost:<dashboard-port>
}
```

**DNS:** Wildcard A record `*.atlas-dashboards.com` pointing to VPS public IP (Cloudflare, DNS-only mode).

**Important:** `default_bind` must be set to the public IP to avoid conflict with Tailscale binding port 443 on its own interface.

### Firewall

Ports open: SSH, 80 (HTTP/Let's Encrypt), 443 (HTTPS/dashboards), tailscale0 interface.

**IMPORTANT:** All Docker container ports (gateway, bridge) MUST bind to `127.0.0.1` to prevent public exposure. Docker's `-p` port publishing bypasses host firewall rules (UFW/iptables). Use `127.0.0.1:HOST_PORT:CONTAINER_PORT` format in docker-compose.yml — never `HOST_PORT:CONTAINER_PORT` alone.

---

## Deploy Scripts Reference

### `deploy-client.sh`
Full Docker orchestration. Takes `intake-values.json` → produces running container.

### `install-a.sh`
Copies template files into a workspace. 7 phases:
1. Directory structure (brain/, memory/, db/, skills/, etc.)
2. Workspace identity templates (SOUL, AGENTS, USER, MEMORY, IDENTITY, TOOLS, HEARTBEAT)
3. Skills (9 directories with SKILL.md + skill.json)
4. Helper scripts
5. Databases (tasks.db from tasks.sql, auth.db from auth.sql)
6. Brain scaffold (index.md, knowledge/ templates, projects/ routing) + Memory scaffold (decisions.md, patterns.md, corrections.md, people/) + cron-manifest.json
7. Executive Dashboard (source + build)

Idempotent — skips existing files unless `--force`.

### `generate-config.sh`
Replaces `[PLACEHOLDER]` tokens from intake JSON. 4 phases:
1. Token replacement in `.md` files (32+ tokens across workspace, brain/, memory/)
2. Dashboard + DB trigger personalization
3. `register-crons.sh` generation (reads `cron-manifest.json` + skill.json metadata + IANA timezone)
4. Dashboard state (`dashboard-state.json`) + environment (`.env.local`)

### `setup-dashboard.sh`
Makes dashboard accessible. Takes `<agent-name> [workspace-path] [port]`. 4 phases:
1. Auth setup (SESSION_SECRET generation, auth.db user seeding with email + bcrypt password)
2. Caddy config snippet + reload
3. Dashboard rebuild (`npm run build`)
4. Systemd service creation

### Config Defaults (merged during deploy Phase 3)

**`config-defaults-security.json`** — Safety baseline:
- `denyCommands`: blocks camera, screen record, calendar/contacts/reminders write
- `browser`: enabled, headless, no sandbox (Docker compat)
- `dmScope`: per-channel-peer (isolates DM conversations)

**`config-defaults-features.json`** — Feature parity:
- `memorySearch`: hybrid (MMR lambda=0.7, temporal decay 30-day half-life), `extraPaths` includes `brain/` for QMD indexing
- `compaction`: preserve 5 recent turns, memory flush on compaction
- `heartbeat`: every 30 minutes (`every: "30m"`) — periodic context check-ins
- `web`: search + fetch enabled
- `sessions.visibility`: all
- `hooks`: boot-md, bootstrap-extra-files, session-memory enabled

**Optional keys from intake:**
- `GEMINI_API_KEY` → `plugins.entries.google.config.webSearch.apiKey` + `tools.web.search.provider: "google"`
- `OPENAI_API_KEY` → `agents.defaults.memorySearch.embedding`

**Google OAuth (Phase 5b):**
- Reads `GOOGLE_REFRESH_TOKEN`, `GOOGLE_OAUTH_EMAIL`, `GOOGLE_OAUTH_SCOPES` from intake JSON
- Writes `google-credentials.json` + `google-tokens.json` to `~/.openclaw/secrets/` inside container
- **Deploy host env vars required:** `ATLAS_GOOGLE_CLIENT_ID`, `ATLAS_GOOGLE_CLIENT_SECRET`
- Scope-aware: auto-disables `inbox-triage` if `gmail.modify` not in granted scopes

---

## Package Architecture

### Three Layers

| Layer | What | Where |
|-------|------|-------|
| **OpenClaw Runtime** | Agent engine, gateway, cron scheduling | Docker image (`ghcr.io/openclaw/openclaw`) |
| **EA Agent Package** | Skills, templates, deploy scripts, dashboard | This repo (`~/atlas-ea-agent/`) |
| **Client Workspace** | Personalized identity, brain/ vault, memory/, DBs | `~/clients/<name>/openclaw-home/.openclaw/workspace/` |

### Repo Structure

```
atlas-ea-agent/
├── core/
│   ├── workspace/          # 7 identity templates (*-template.md) with [PLACEHOLDER] tokens
│   ├── skills/             # 9 skill directories (SKILL.md + skill.json each)
│   ├── scripts/            # Helper scripts (google-api.sh, fathom-api.sh)
│   ├── brain/              # Knowledge vault templates
│   │   ├── index-template.md
│   │   ├── knowledge/      # 9 reference doc templates (company, ea, security, etc.)
│   │   └── projects/       # Project routing template
│   ├── memory/             # Working memory scaffold
│   │   ├── decisions.md
│   │   ├── patterns.md
│   │   ├── corrections.md
│   │   └── people/         # Empty dir (populated at runtime)
│   └── cron/
│       └── cron-manifest.json  # Central schedule definition for all 9 skills
├── db/sqlite/
│   ├── schemas/            # SQL schema files (tasks.sql, auth.sql)
│   └── scripts/            # tasks.sh CLI
├── deploy/                 # Deploy scripts, playbook, intake schema, config defaults
├── executive-dashboard/
│   └── local/              # Next.js dashboard source
├── docs/                   # Permission tier system, post-deploy checklist
├── examples/               # Example intake-values.json
└── references/             # Reference materials
```

### Workspace Identity Files

Templates in `core/workspace/` use `[PLACEHOLDER]` tokens (documented in `core/workspace/TOKENS.md`). During deployment, `generate-config.sh` replaces tokens with values from `intake-values.json`.

| File | Purpose | Deployed To |
|------|---------|-------------|
| `SOUL-template.md` | Agent identity, values, personality | workspace root |
| `AGENTS-template.md` | Operating rules, commands, multi-user roles | workspace root |
| `USER-template.md` | Executive profile | workspace root |
| `MEMORY-template.md` | Memory routing doc + pointers to brain/ and memory/ | workspace root |
| `IDENTITY-template.md` | Agent name + emoji | workspace root |
| `HEARTBEAT-template.md` | Periodic check-in behavior | workspace root |
| `TOOLS-template.md` | Tool setup | workspace root |
| `TOKENS.md` | Token reference (dev only, not deployed) | -- |

### Brain Templates (Knowledge Vault)

Templates in `core/brain/` are copied to `workspace/brain/` during install. Token suffixes (`-template`) are stripped.

| File | Purpose | Deployed To |
|------|---------|-------------|
| `index-template.md` | Brain routing doc | `brain/index.md` |
| `knowledge/company-template.md` | Company context | `brain/knowledge/company.md` |
| `knowledge/ea-template.md` | Human EA integration | `brain/knowledge/ea.md` |
| `knowledge/atlas-template.md` | Atlas support contact | `brain/knowledge/atlas.md` |
| `knowledge/security-template.md` | Prompt injection defense | `brain/knowledge/security.md` |
| `knowledge/escalation-template.md` | Escalation procedures | `brain/knowledge/escalation.md` |
| `knowledge/workflows-template.md` | Reusable processes | `brain/knowledge/workflows.md` |
| `knowledge/big-three-goals-template.md` | Executive priorities | `brain/knowledge/big-three-goals.md` |
| `knowledge/team-template.md` | Team directory | `brain/knowledge/team.md` |
| `knowledge/task-management-protocol.md` | Task protocol (no tokens) | `brain/knowledge/task-management-protocol.md` |
| `projects/projects-template.md` | Project routing file | `brain/projects/projects.md` |

### Memory Scaffold

Scaffold files in `core/memory/` are copied to `workspace/memory/` during install.

| File | Purpose |
|------|---------|
| `decisions.md` | Key decisions with reasoning and dates |
| `patterns.md` | Confirmed workflows, conventions, preferences |
| `corrections.md` | Mistakes + correct approach + reference data |
| `people/` | Empty directory — populated at runtime with one file per person |

### Cron Manifest

`core/cron/cron-manifest.json` is the central schedule definition. It defines all 9 skills with:
- Default cron schedule + human-readable note
- Session type (main/isolated) and `lightContext` flag
- Delivery target and mode
- Intake override keys (for client schedule customization)

`generate-config.sh` reads this manifest to produce `register-crons.sh`.

### Skills (9 total)

Each skill has a `SKILL.md` (behavior) + `skill.json` (schedule, delivery, session config) in `core/skills/<name>/`.

**Client-Facing (7):**

| Skill | Session | lightContext | Schedule | Integrations |
|-------|---------|-------------|----------|--------------|
| `start-of-day-report` | Main | No | Weekday 7am | Google Calendar, Gmail |
| `end-of-day-report` | Main | No | Mon-Thu 4pm | Google Calendar |
| `weekly-review` | Main | No | Friday 4pm | Google Calendar |
| `inbox-triage` | Isolated | **Yes** | 8am + 1pm weekdays | Gmail (gmail.modify) |
| `meeting-prep` | Main | No | 3pm weekdays | Google Calendar |
| `meeting-debrief` | Main | No | Every 15min, 7am-6pm | Fathom |
| `knowledge-audit` | Main | No | Friday 5pm | None (audits workspace) |

**Ops — Atlas Team Only (2):**

| Skill | Session | lightContext | Schedule | Delivers To |
|-------|---------|-------------|----------|-------------|
| `atlas-health-check` | Isolated | **Yes** | Daily 6am | Atlas Slack `#client-{name}` |
| `security-maintenance` | Isolated | **Yes** | Daily 5am | Atlas Slack `#client-{name}` |

**Session types:**
- **Main** — loads full workspace context (tasks, memory, conversation history)
- **Isolated** — stateless, no history between runs

**lightContext:** When `true` in skill.json, the skill runs with stripped bootstrap context. Only SKILL.md is loaded as primary context with on-demand file reads. Reduces token usage for execution-only tasks.

**Delivery modes:**
- **Relay** (main session) — `sessions_send` routes output to group DM channel
- **Announce** (isolated) — OpenClaw delivers agent output natively
- **Atlas target** — explicit `message tool` post to Atlas Slack channel

### Databases

SQLite databases initialized from `db/sqlite/schemas/`:

| Database | Key Tables |
|----------|-----------|
| `tasks.db` | projects, tasks, tags, task_tags, activity_log, sacred_six_history, alerts |
| `auth.db` | users, sessions (dashboard auth) |

**Retired databases** (data now lives in markdown files):
- `meetings.db` -- replaced by `brain/meetings/debriefs/` (markdown files, indexed by QMD)
- `people.db` -- replaced by `memory/people/` (one file per person)
- `learnings.db` -- replaced by `memory/patterns.md`, `memory/decisions.md`

**Task status flow:** `backlog -> today -> in_progress -> blocked -> needs_review -> done -> archive`

### Memory System (QMD Backend)

Four layers:
- **`memory/YYYY-MM-DD.md`** — Raw session notes and checkpoints (short-term)
- **`MEMORY.md`** — Routing doc with pointers + active focus (always loaded)
- **`memory/{decisions,patterns,corrections,people/}`** — Topic-based working memory (auto-indexed by QMD)
- **`brain/`** — Polished knowledge vault (indexed via `memorySearch.extraPaths`)

Backend: **QMD** (local GGUF embeddings, vector + BM25 + reranking). Configured in `config-defaults-features.json`.

### Multi-User Roles

| Role | Permissions |
|------|------------|
| **EXECUTIVE** | Full authority |
| **EA** | Tasks, reports; no security/strategic config |
| **SYSTEM** (cron) | Execute skill as documented |
| **Unknown** | Helpful but no elevated permissions |

### Executive Dashboard

**Stack:** Next.js 16 + React 19 + TypeScript + Tailwind CSS 4 + `better-sqlite3`

Reads directly from SQLite databases and workspace files. Auth via SQLite-based password auth (email + bcrypt, seeded at deploy time).

**Features:**
- Big Three (top executive priorities)
- Today's Focus + Sacred Six task board
- Meeting Debriefs (file-based, reads from `brain/meetings/debriefs/`)
- Brain CRUD (browse/edit brain/ knowledge vault files)
- KPIs + Hours Saved metric
- SOD/EOD/Weekly reports

For Docker clients, `DOCKER_COMPOSE_DIR` env var routes CLI calls through `docker compose exec` instead of bare `openclaw` commands. See `src/lib/openclaw-cli.ts`.

---

## Troubleshooting

| Issue | Check |
|-------|-------|
| Container won't start | `docker compose logs openclaw-gateway` — config error? port conflict? |
| Port conflict | Check `.env` for `CLIENT_GATEWAY_PORT`. `ss -tlnp \| grep <port>` |
| Permission denied (Docker) | Use `sg docker -c "..."` or re-login after adding to docker group |
| Agent not responding | Container healthy? Model configured? Channel connected? |
| Gateway start blocked | Config needs `gateway.mode=local` — deploy script sets this |
| File permission errors | `docker run --rm -v <config-dir>:/data alpine chmod -R a+rwX /data` |
| Cron not firing | `openclaw cron list` — registered? Timezone correct? Channel connected? |
| `--no-deliver` error | Only valid with `--session isolated`. Main session uses `NO_REPLY` pattern. |
| Duplicate cron jobs | Re-run `register-crons.sh` — clears all existing jobs first |
| brain/ scaffold missing | Re-run `install-a.sh --force` — Phase 6 creates brain/ and memory/ |
| QMD not indexing brain/ | Check `memorySearch.extraPaths` in `openclaw.json` includes `brain/` |
| Dashboard won't load | `systemctl status dashboard-<name>` — service running? Port correct? |
| Dashboard auth failing | `.env.local` has SESSION_SECRET? Users seeded in auth.db? (`sqlite3 db/auth.db "SELECT email FROM users"`) |
| Dashboard shows wrong data | Check `WORKSPACE_PATH` in `.env.local` — must point to client's workspace |
| Caddy not serving | Check `default_bind` is set to public IP. `sudo systemctl status caddy` |
| Meeting debriefs not showing | Check `brain/meetings/debriefs/` directory exists and has `.md` files |

### Key Gotchas

1. **`sg docker -c "..."`** — required if you haven't re-logged since adding user to docker group
2. **Container UID mismatch** — container runs as `node` (UID 1000), host user may differ. Deploy script handles this with `chmod -R a+rwX`
3. **IANA timezone required** — `EXECUTIVE_TIMEZONE_IANA` (e.g., `America/New_York`) is required for cron generation. UTC offsets are not accepted
4. **Model must support tool-calling** — `sessions_send` relay pattern requires native tool-use support (Claude works; some third-party models output tool calls as text instead of invoking them)
5. **`--model` only works on isolated sessions** — main session crons use the gateway's default model regardless of `--model` flag
6. **System events are async** — main session `--system-event` enqueues for next heartbeat. `--wake now` triggers immediate heartbeat, but cron run log shows "queued" not "executed"
7. **Dashboard needs OS env vars** — Next.js production mode doesn't auto-load `.env.local` server vars. Systemd `Environment=` or inline prefix required
8. **Atlas ops skills need `ATLAS_SLACK_CHANNEL_ID`** — health check + security audit are silently skipped during cron registration if this field is missing from intake
9. **cron-manifest.json must be in workspace root** — `register-crons.sh` reads from workspace, not the package directory
10. **lightContext skills need self-contained SKILL.md** — they don't receive bootstrap context, so all instructions must be in the skill file

---

## Key Developer Patterns

**Adding a new skill:** Create `core/skills/<name>/SKILL.md` + `skill.json`. Add entry to `core/cron/cron-manifest.json`. Add intake flag in `deploy/onboarding-intake.json` if optional. Re-run `install-a.sh` to copy to workspace.

**Modifying templates:** Edit `core/workspace/<name>-template.md`. Tokens documented in `core/workspace/TOKENS.md`. `install-a.sh` skips existing files by default.

**Modifying brain/ templates:** Edit files in `core/brain/`. Knowledge templates use `-template.md` suffix (stripped during install). Non-template files (e.g., `task-management-protocol.md`) are copied as-is.

**Modifying memory scaffold:** Edit files in `core/memory/`. These are starter files — agents modify them at runtime.

**Modifying DB schemas:** Edit `db/sqlite/schemas/<name>.sql`. Only `tasks.sql` and `auth.sql` exist. Delete existing `.db` and re-run `db/sqlite/init-databases.sh` (no migration system).

**Modifying cron schedules:** Edit `core/cron/cron-manifest.json` (central source of truth). Also update the corresponding `skill.json` default_schedule for consistency.

**Full playbook:** See `deploy/DEPLOYMENT-PLAYBOOK.md` for the complete 9-phase deployment guide with checklists.

### Post-Deploy Logging (Required)

After every deployment, create two log entries:

1. **Deploy log:** `deploy/logs/deploys/YYYY-MM-DD-<client-name>.md` — client info, ports, issues hit, fixes applied, pairing status, post-deploy state.
2. **Changelog** (if applicable): Append to `deploy/logs/CHANGELOG.md` — any changes made to shared templates or deploy scripts during this deployment.

Use client name (not agent name) in the filename to avoid collisions.
