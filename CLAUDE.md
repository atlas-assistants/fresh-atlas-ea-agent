# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

---

## What This Is

**Atlas EA Agent** is an AI Executive Assistant package built on the [OpenClaw](https://docs.openclaw.ai) platform. It deploys as a Docker container on an Atlas-managed VPS, serving a single executive via Slack/Telegram/WhatsApp/Discord.

This repo is the **package** (templates, skills, deploy scripts, dashboard source). Each client gets a personalized deployment at `~/clients/<client-first>-<client-last>-<agent-name>/` on the deployment VPS.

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
| 4 | Overlay template (`install-a.sh --force`) — 13 workspace files, 8 skills, 4 DBs, dashboard | Yes |
| 5 | Personalize (`generate-config.sh`) — 32+ token replacements, `register-crons.sh`, dashboard state | Yes |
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
        ├── MEMORY.md             # Long-term facts (<4KB)
        ├── HEARTBEAT.md          # Periodic check-in behavior
        ├── TOOLS.md              # Tool setup
        ├── second-brain/         # Reference docs (COMPANY, EA, SECURITY, etc.)
        ├── skills/               # 8 skill directories (SKILL.md + skill.json each)
        ├── scripts/              # Helper scripts (google-api.sh, tasks.sh, etc.)
        ├── db/                   # 4 SQLite databases (tasks, meetings, people, learnings)
        ├── executive-dashboard/  # Next.js dashboard source
        ├── memory/               # Daily session logs (YYYY-MM-DD.md)
        ├── reports/              # SOD/EOD state files
        ├── meetings/             # prep/ and debriefs/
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

---

## Deploy Scripts Reference

### `deploy-client.sh`
Full Docker orchestration. Takes `intake-values.json` → produces running container.

### `install-a.sh`
Copies template files into a workspace. 7 phases: directories, identity templates, skills, scripts, databases, second brain, dashboard. Idempotent — skips existing files unless `--force`.

### `generate-config.sh`
Replaces `[PLACEHOLDER]` tokens from intake JSON. 4 phases:
1. Token replacement in `.md` files (32+ tokens)
2. Dashboard + DB trigger personalization
3. `register-crons.sh` generation (from `skill.json` metadata + IANA timezone)
4. Dashboard state (`dashboard-state.json`) + environment (`.env.local`)

### `setup-dashboard.sh`
Makes dashboard accessible. Takes `<agent-name> [workspace-path] [port]`. 4 phases:
1. Auth.js config (NEXTAUTH_SECRET, Google OAuth, allowed emails)
2. Caddy config snippet + reload
3. Dashboard rebuild (`npm run build`)
4. Systemd service creation

### Config Defaults (merged during deploy Phase 3)

**`config-defaults-security.json`** — Safety baseline:
- `denyCommands`: blocks camera, screen record, calendar/contacts/reminders write
- `browser`: enabled, headless, no sandbox (Docker compat)
- `dmScope`: per-channel-peer (isolates DM conversations)

**`config-defaults-features.json`** — Feature parity:
- `memorySearch`: hybrid (MMR lambda=0.7, temporal decay 30-day half-life)
- `compaction`: preserve 5 recent turns, memory flush on compaction
- `heartbeat`: every 30m, uses Haiku (cost-optimized)
- `web`: search + fetch enabled
- `sessions.visibility`: all
- `hooks`: boot-md, bootstrap-extra-files, session-memory enabled

**Optional keys from intake:**
- `BRAVE_API_KEY` → `tools.web.search.apiKey`
- `OPENAI_API_KEY` → `agents.defaults.memorySearch.embedding`

---

## Package Architecture

### Three Layers

| Layer | What | Where |
|-------|------|-------|
| **OpenClaw Runtime** | Agent engine, gateway, cron scheduling | Docker image (`ghcr.io/openclaw/openclaw`) |
| **EA Agent Package** | Skills, templates, deploy scripts, dashboard | This repo (`~/atlas-ea-agent/`) |
| **Client Workspace** | Personalized identity, DBs, daily logs | `~/clients/<name>/openclaw-home/.openclaw/workspace/` |

### Repo Structure

```
atlas-ea-agent/
├── core/
│   ├── workspace/          # 13 identity templates (*-template.md) with [PLACEHOLDER] tokens
│   ├── skills/             # 8 skill directories (SKILL.md + skill.json each)
│   ├── scripts/            # Helper scripts (google-api.sh, fathom-api.sh, learnings.sh)
│   └── second-brain/       # Reference doc templates
├── db/sqlite/
│   ├── schemas/            # 4 SQL schema files (tasks, meetings, people, learnings)
│   └── scripts/            # tasks.sh CLI
├── deploy/                 # Deploy scripts, playbook, intake schema, config defaults
├── executive-dashboard/
│   └── local/              # Next.js dashboard source
├── docs/                   # Permission tier system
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
| `MEMORY-template.md` | Long-term facts (<4KB) | workspace root |
| `HEARTBEAT-template.md` | Periodic check-in behavior | workspace root |
| `TOOLS-template.md` | Tool setup | workspace root |
| `COMPANY-template.md` | Company context | `second-brain/` |
| `EA-template.md` | Human EA integration | `second-brain/` |
| `ATLAS-template.md` | Atlas support contact | `second-brain/` |
| `SECURITY-template.md` | Prompt injection defense | `second-brain/` |
| `ESCALATION-template.md` | Escalation procedures | `second-brain/` |
| `WORKFLOWS-template.md` | Reusable processes | `second-brain/` |
| `TOKENS.md` | Token reference (dev only, not deployed) | — |

### Skills (8 total)

Each skill has a `SKILL.md` (behavior) + `skill.json` (schedule, delivery, session config) in `core/skills/<name>/`.

**Client-Facing (6):**

| Skill | Session | Schedule | Integrations |
|-------|---------|----------|--------------|
| `start-of-day-report` | Main | Weekday 7am | Google Calendar, Gmail |
| `end-of-day-report` | Main | Mon-Thu 4pm | Google Calendar |
| `weekly-review` | Main | Friday 4pm | Google Calendar |
| `inbox-triage` | Isolated | 6am + 3:30pm | Gmail, Zapier MCP |
| `meeting-prep` | Isolated | 6am weekdays | Google Calendar |
| `meeting-debrief` | Isolated | Every 15min, 7am-6pm | Fathom |

**Ops - Atlas Team Only (2):**

| Skill | Session | Schedule | Delivers To |
|-------|---------|----------|-------------|
| `atlas-health-check` | Isolated | Weekday 6am | Atlas Slack `#client-{name}` |
| `security-maintenance` | Isolated | Weekday 5am | Atlas Slack `#client-{name}` |

**Session types:**
- **Main** — loads full workspace context (tasks, memory, conversation history)
- **Isolated** — stateless, no history between runs

**Delivery modes:**
- **Relay** (main session) — `sessions_send` routes output to group DM channel
- **Announce** (isolated) — OpenClaw delivers agent output natively
- **Atlas target** — explicit `message tool` post to Atlas Slack channel

### Databases

Four SQLite databases with FTS5, initialized from `db/sqlite/schemas/`:

| Database | Key Tables |
|----------|-----------|
| `tasks.db` | projects, tasks, tags, task_tags, activity_log, sacred_six_history, alerts |
| `meetings.db` | meetings (Fathom-sourced) |
| `people.db` | people, people_notes |
| `learnings.db` | learnings |

**Task status flow:** `backlog -> today -> in_progress -> blocked -> needs_review -> done -> archive`

### Multi-User Roles

| Role | Permissions |
|------|------------|
| **EXECUTIVE** | Full authority |
| **EA** | Tasks, reports; no security/strategic config |
| **SYSTEM** (cron) | Execute skill as documented |
| **Unknown** | Helpful but no elevated permissions |

### Executive Dashboard

**Stack:** Next.js 16 + React 19 + TypeScript + Tailwind CSS 4 + `better-sqlite3`

Reads directly from SQLite databases via raw SQL. Auth via Auth.js (Google OAuth + email allowlist).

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
| Dashboard won't load | `systemctl status dashboard-<name>` — service running? Port correct? |
| Dashboard auth failing | `.env.local` has creds? Redirect URI matches Google OAuth config? |
| Dashboard shows wrong data | Check `WORKSPACE_PATH` in `.env.local` — must point to client's workspace |
| Caddy not serving | Check `default_bind` is set to public IP. `sudo systemctl status caddy` |

### Key Gotchas

1. **`sg docker -c "..."`** — required if you haven't re-logged since adding user to docker group
2. **Container UID mismatch** — container runs as `node` (UID 1000), host user may differ. Deploy script handles this with `chmod -R a+rwX`
3. **IANA timezone required** — `EXECUTIVE_TIMEZONE_IANA` (e.g., `America/New_York`) is required for cron generation. UTC offsets are not accepted
4. **Model must support tool-calling** — `sessions_send` relay pattern requires native tool-use support (Claude works; some third-party models output tool calls as text instead of invoking them)
5. **`--model` only works on isolated sessions** — main session crons use the gateway's default model regardless of `--model` flag
6. **System events are async** — main session `--system-event` enqueues for next heartbeat. `--wake now` triggers immediate heartbeat, but cron run log shows "queued" not "executed"
7. **Dashboard needs OS env vars** — Next.js production mode doesn't auto-load `.env.local` server vars. Systemd `Environment=` or inline prefix required
8. **Atlas ops skills need `ATLAS_SLACK_CHANNEL_ID`** — health check + security audit are silently skipped during cron registration if this field is missing from intake

---

## Key Developer Patterns

**Adding a new skill:** Create `core/skills/<name>/SKILL.md` + `skill.json`. Add intake flag in `deploy/onboarding-intake.json` if optional. Re-run `install-a.sh` to copy to workspace.

**Modifying templates:** Edit `core/workspace/<name>-template.md`. Tokens documented in `core/workspace/TOKENS.md`. `install-a.sh` skips existing files by default.

**Modifying DB schemas:** Edit `db/sqlite/schemas/<name>.sql`. Delete existing `.db` and re-run `db/sqlite/init-databases.sh` (no migration system).

**Full playbook:** See `deploy/DEPLOYMENT-PLAYBOOK.md` for the complete 9-phase deployment guide with checklists.

### Post-Deploy Logging (Required)

After every deployment, create two log entries:

1. **Deploy log:** `deploy/logs/deploys/YYYY-MM-DD-<client-name>.md` — client info, ports, issues hit, fixes applied, pairing status, post-deploy state.
2. **Changelog** (if applicable): Append to `deploy/logs/CHANGELOG.md` — any changes made to shared templates or deploy scripts during this deployment.

Use client name (not agent name) in the filename to avoid collisions.
