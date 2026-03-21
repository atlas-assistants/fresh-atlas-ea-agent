# Atlas EA Agent — Deployment Playbook

> Internal Atlas team playbook for deploying an AI Executive Assistant to a client.
> Docker-based pipeline: Intake Form → `deploy-client.sh` → Manual Config → Go-Live.

*Version: 4.0.0 | Updated: 2026-03-15 | Architecture: v2*

---

## Quick Reference

| Phase | Owner | Duration | Automated? |
|-------|-------|----------|------------|
| 0. Intake & Context Extraction | Colin + Client | Async (client self-serve) | Intake web app |
| 1. Internal Prep | Russ (validate) | 15 min | Checklist |
| 2. Infrastructure | Paolo | 15-20 min | Mostly manual |
| 3. Deploy Agent | Paolo | 10-15 min | **`deploy-client.sh`** |
| 4. Manual Configuration | Paolo + Colin | 15-20 min | Interactive CLI |
| 5. Integrations | Paolo + Client | 20-30 min | Semi-manual |
| 6. Dashboard Access | Paolo | 10 min | **`setup-dashboard.sh`** |
| 7. Smoke Test | Paolo | 15 min | Manual |
| 8. Handoff & Training | Colin + Client | 30-45 min | Manual |
| 9. Go-Live & Week 1 | Colin | Ongoing | Monitoring |
| **Total** | | **~2.5-3 hours** (spread across 1-2 days) | |

### v2 Architecture Overview

The v2 agent uses a **markdown-first** architecture with two key directories:

| Directory | Purpose | Indexed by QMD |
|-----------|---------|----------------|
| `brain/` | Obsidian-style knowledge vault — reference docs, project plans, reports, meeting debriefs | Yes (via `memorySearch.extraPaths`) |
| `memory/` | Working memory — daily session logs, decisions, patterns, corrections, people files | Yes (auto-indexed) |

**Retired from v1:** `meetings.db`, `people.db`, `learnings.db`, `second-brain/` directory, root-level knowledge files (COMPANY.md, EA.md, etc. — now in `brain/knowledge/`).

**Active databases (v2):** Only `tasks.db` (task board) and `auth.db` (dashboard auth).

### What's Automated vs Manual

| Automated (`deploy-client.sh`) | Manual (deploy team) |
|-------------------------------|---------------------|
| Client directory creation | VPS provisioning (one-time) |
| Docker Compose config | Caddy + DNS setup (one-time per VPS) |
| `openclaw setup` + config patch | Model configuration (API key) |
| Production config defaults (security + features) | Channel adapter (bot tokens) |
| Atlas template overlay (brain/ + memory/ scaffold) | Atlas Slack adapter (bot tokens) |
| Token replacement (32+ tokens) | Client channel IDs (config call with client) |
| `register-crons.sh` generation (from cron-manifest.json) | Dashboard user setup (`setup-dashboard.sh`) |
| **Cron job registration** (via `docker compose exec`) | Dashboard auth setup (`setup-dashboard.sh`) |
| Dashboard state generation | Smoke testing |
| Container startup + health check | Handoff & training |
| Permission fixes | |

---

## Phase 0: Intake & Context Extraction

**Goal:** Collect everything needed to deploy the agent. No follow-up data-chasing.

**Duration:** Async — client fills out intake form on their own time.

### Current Process (Existing Clients)

1. Client applies via waitlist
2. Colin cherry-picks clients to onboard
3. Colin sends client the intake app URL with instructions
4. Client fills out the 8-section form at their own pace
5. Client clicks "Submit to Atlas" when done
6. Colin reviews in admin dashboard, fills admin-only fields, exports `intake-values.json`

> **No discovery call needed for existing clients.** The intake form is self-serve.
> When we go external, Phase 0 will include a sales call before sending the intake form.

### Intake Web App

**URL:** https://agent-deployment-intake.vercel.app

**Two-step flow:**
1. **Client fills out** the 8-section form (Executive Profile, Company Context, Goals & Context, Name Your EA Agent, Human EA, Communication & Tools, AI Model & Billing, Skills & Schedule). The app auto-saves progress and validates required fields. Client clicks "Submit to Atlas" when done.
2. **Atlas admin reviews** at `/admin` — sees client data read-only, fills admin-only fields (see below), then clicks "Export" to generate `intake-values.json` for `deploy-client.sh`.

The client can also pre-fill fields from uploaded documents (PDF/DOCX/MD/TXT) via Claude extraction.

**What's client-facing vs admin-only:**
- Client provides: executive profile, company context, goals, agent name, EA info, communication platform + tools, AI provider choice + auth method (OAuth/API key) + model assignment preference, skill preferences + schedule
- Admin fills (before deploy): Atlas Slack fields (`ATLAS_SUPPORT_NAME`, `ATLAS_SUPPORT_USER_ID`, `ATLAS_SLACK_CHANNEL_ID`, `ATLAS_SLACK_APP_TOKEN`, `ATLAS_SLACK_BOT_TOKEN`), Permission Tiers, `GEMINI_API_KEY`, model slot overrides (if atlas-optimized)
- Admin fills (during/after config call): `EXECUTIVE_CHANNEL_ID` (required — exec's platform user ID for DM delivery), `EA_CHANNEL_ID` (if applicable), API keys (`ANTHROPIC_API_KEY`, `OPENAI_API_KEY`) — these require the client's accounts to be set up first

### Permission Tiers

The intake form asks the client: "How would you like to manage your EA agent?" Their answer informs the permission tier, which Colin finalizes in the admin panel before export.

| Client's Answer | Maps To | Tier Name | Meaning |
|----------------|---------|-----------|---------|
| "Set it and forget it" | **T1** | Operator | Atlas handles all updates and customizations |
| "Occasional tweaks" | **T1** | Operator | Client requests changes through Atlas (default) |
| "I'm AI-savvy" | **T2** | Manager | Client can customize and configure their agent directly |
| *(Atlas only)* | **T3** | Admin | Full system access — Atlas team only |

**Defaults:** Executive = `T1`, EA = `T2`, Atlas = always `T3`.
**Rule of thumb:** When unsure, assign the lower tier. Upgrading is easy; breaking things is not.

Common combinations:
| Scenario | Client | EA | Use Case |
|----------|--------|-----|----------|
| Standard | T1 | T2 | Most common. Client focuses on outcomes, EA handles config. |
| Hands-off | T1 | T1 | Both prefer Atlas to manage everything. |
| Power user | T2 | T2 | Technical client wants to customize alongside EA. |
| Founder/builder | T2 | T1 | Technical founder with less technical EA. |

See `docs/permission-tier-system.md` for full tier definitions and upgrade process.

### Post-Submission Deliverables

| Item | Owner | Deadline |
|------|-------|----------|
| Admin review + export `intake-values.json` | Colin | Within 24 hours of submission |
| Internal handoff to Russ for validation | Colin | Same day as export |
| Client confirmation email with next steps | Colin | Same day |

### Intake Form → `intake-values.json`

See `examples/intake-values-example.json` for the full example. Field sources:

| Intake Section | Source | When |
|----------------|--------|------|
| `EXECUTIVE_*`, `HANDS_ON_PREFERENCE`, `WORKING_HOURS_*` | Client: Executive Profile | Client fills |
| `COMPANY_*`, `TEAM_CONTEXT` | Client: Company Context | Client fills |
| `AGENT_NAME` | Client: Name Your EA Agent | Client fills |
| `GOAL_*`, `CHALLENGE_*`, `PROJECT_*` | Client: Goals & Context | Client fills |
| `EA_*` (name, timezone) | Client: Human EA | Client fills |
| `PRIMARY_CHANNEL`, `INTEGRATIONS_USED` | Client: Communication & Tools | Client fills |
| `PROVIDER_CHOICE`, `AUTH_METHOD_*`, `MODEL_ASSIGNMENT` | Client: AI Model & Provider | Client fills |
| `PRIMARY_MODEL`, `BACKGROUND_MODEL`, `HEARTBEAT_MODEL`, `COMPACTION_MODEL`, `FALLBACK_MODELS` | Client: AI Model & Provider (custom only) | Client fills (or atlas-optimized defaults applied at export) |
| `ANTHROPIC_API_KEY`, `OPENAI_API_KEY` | Admin: Client API Keys | During config call |
| `SKILL_*`, `*_LOCAL_TIME` | Client: Skills & Schedule | Client fills |
| `ATLAS_SUPPORT_NAME`, `ATLAS_SUPPORT_USER_ID` | Admin: Atlas Support | Before deploy |
| `ATLAS_SLACK_CHANNEL_ID`, `ATLAS_SLACK_APP_TOKEN`, `ATLAS_SLACK_BOT_TOKEN` | Admin: Atlas Slack adapter | Before deploy |
| `EXECUTIVE_PERMISSION_TIER`, `EA_PERMISSION_TIER`, `ATLAS_SUPPORT_PERMISSION_TIER` | Admin: Permission Tiers | Before deploy |
| `GEMINI_API_KEY` | Admin/Client: Gemini API key (aistudio.google.com) | Before deploy |
| `EXECUTIVE_CHANNEL_ID`, `EA_CHANNEL_ID` | Admin: Client Channel | During/after config call |

### Discovery Call Script (Future — External Sales)

> **Not used for existing clients.** Kept here for when Atlas goes to market externally.
> In the external flow: sales call → send intake form → client fills out → admin review → deploy.

<details>
<summary>Click to expand discovery call question script</summary>

**Executive Profile:**
- "What's your full name and title?"
- "Where are you based? What timezone?"
- "How do you prefer updates — bullet points, detailed summaries, or something else?"
- "How do you make decisions? Options with trade-offs, or a single recommendation?"

**Company Context:**
- "Give me the one-liner on what [company] does."
- "What's the company mission?"
- "Key people — direct reports, co-founders, board?"
- "Website?"

**Name Your EA Agent:**
- "What name would you like for your EA agent?"

**Goals & Context:**
- "What do you want to achieve in the next 90 days?"
- "Biggest time drain that shouldn't be?"
- "Key projects underway?"

**Human EA:**
- "Do you have a human EA who will also interact with the agent?"
- "If so — name and timezone?"

**Tools & Integrations:**
- "Google Workspace (Calendar + Gmail)?" *(required for most skills)*
- "Fathom or another meeting recorder?" *(needed for meeting debriefs)*
- "Which messaging platform — Slack, Telegram, WhatsApp, or Discord?" *(Slack recommended)*

**Schedule Preferences:**
- "What time do you start your day? Wrap up?"
- "Morning briefing at [7am their time]?"
- "End of day wrap at [4pm their time]?"
- "Weekends or strictly weekdays?"

</details>

---

## Phase 1: Internal Prep

**Goal:** Verify we have everything before touching infrastructure.

**Owner:** Russ (validates intake completeness) → hands off to Paolo (deployment)

**Duration:** 15 minutes

### Checklist (Russ validates)

- [ ] `intake-values.json` exported from [intake app](https://agent-deployment-intake.vercel.app) — all required fields filled
- [ ] Executive profile, company context, goals — no blanks
- [ ] Schedule preferences use local times + IANA timezone (`EXECUTIVE_TIMEZONE_IANA`)
- [ ] Permission tiers set in admin panel (`EXECUTIVE_PERMISSION_TIER`, `EA_PERMISSION_TIER`) — defaults: exec=T1, EA=T2
- [ ] Atlas Slack fields set in admin panel (`ATLAS_SUPPORT_USER_ID`, `ATLAS_SLACK_CHANNEL_ID`, `ATLAS_SLACK_APP_TOKEN`, `ATLAS_SLACK_BOT_TOKEN`)
- [ ] Channel decision confirmed (Slack / Telegram / WhatsApp / Discord)
- [ ] If Slack: client workspace admin available to approve bot installation
- [ ] If Fathom: client has API key ready
- [ ] Provider choice + auth method confirmed (check `intake-values.json` for `PROVIDER_CHOICE`, `AUTH_METHOD_*`)
- [ ] API keys **not** needed yet — collected during Phase 4.3 config call with client
- [ ] `EXECUTIVE_CHANNEL_ID` is **not** needed yet — filled during Phase 4.3 config call (required for cron delivery)

### Checklist (Paolo confirms)

- [ ] Deployment VPS has capacity (~400MB RAM + ~800MB disk per agent)
- [ ] Deployment time block available (2 hours)

### Go / No-Go

All items checked → Russ hands off to Paolo. Missing items → follow up with Colin. **Do not start with gaps.**

---

## Phase 2: Infrastructure

**Goal:** Deployment VPS ready with Docker, Caddy, and Tailscale.

**Owner:** Paolo

**Duration:** 15-20 minutes (skip if VPS already provisioned)

> **Architecture:** All client agents run as Docker containers on Atlas-managed VPS(es).
> Clients do NOT need their own VPS. Each client's Executive Dashboard is exposed via
> Caddy reverse proxy with subdomain routing and auto-SSL.

### 2.1 VPS Requirements (if provisioning new)

| Spec | Minimum | Recommended |
|------|---------|-------------|
| RAM | 4GB (5-7 agents) | 8GB (12-15 agents) |
| CPU | 2 vCPU | 2+ vCPU |
| Disk | 40GB | 100GB |
| OS | Ubuntu 24.04 LTS | Ubuntu 24.04 LTS |

### 2.2 One-Time VPS Setup (first deployment only)

```bash
# System deps
sudo apt update && sudo apt upgrade -y
sudo apt install -y curl wget git jq sqlite3 build-essential

# Node.js 22 LTS
curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash -
sudo apt install -y nodejs

# Docker
curl -fsSL https://get.docker.com | sh
sudo usermod -aG docker $USER
# Log out/in or use: sg docker -c "docker ps"

# Caddy (reverse proxy for dashboards)
sudo apt install -y debian-keyring debian-archive-keyring apt-transport-https
curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/gpg.key' | sudo gpg --dearmor -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt' | sudo tee /etc/apt/sources.list.d/caddy-stable.list
sudo apt update && sudo apt install -y caddy

# Caddy config structure
sudo mkdir -p /etc/caddy/clients
sudo tee /etc/caddy/Caddyfile > /dev/null << 'EOF'
# Atlas EA Agent — Dashboard Reverse Proxy
# Each client gets a subdomain: {name}.atlas-dashboards.com
import /etc/caddy/clients/*.caddy
EOF
sudo systemctl reload caddy

# Tailscale (for VPS access, NOT for dashboard exposure)
curl -fsSL https://tailscale.com/install.sh | sh
sudo tailscale up

# Firewall
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow ssh
sudo ufw allow 80/tcp    # Caddy HTTP (Let's Encrypt challenge)
sudo ufw allow 443/tcp   # Caddy HTTPS (dashboard access)
sudo ufw allow in on tailscale0
sudo ufw enable

# IMPORTANT: Docker's -p port publishing bypasses UFW entirely by inserting
# its own iptables rules. UFW alone does NOT protect container ports.
# All Docker port bindings MUST use 127.0.0.1 prefix (e.g., 127.0.0.1:19100:18789)
# to prevent public exposure. This is enforced in deploy-client.sh.

# Clone Atlas EA agent package
git clone https://github.com/colin-atlas/atlas-ea-agent.git ~/atlas-ea-agent

# QMD (memory search engine — compiled for container's Node version, not host)
# Must be built inside the OpenClaw container image so native modules (better-sqlite3)
# match the container's Node ABI. See deploy log 2026-03-16 issue #4 for context.
docker pull ghcr.io/openclaw/openclaw:latest
docker run --rm -u root \
  -v $HOME/.local/lib/qmd-node24:/opt/qmd \
  ghcr.io/openclaw/openclaw:latest \
  sh -c "cd /opt/qmd && npm init -y && npm install @tobilu/qmd"
# Verify: ls ~/.local/lib/qmd-node24/node_modules/.package-lock.json
```

> **DNS Setup (once per VPS):** Add a wildcard A record:
> `*.atlas-dashboards.com` → VPS public IP.
> Caddy auto-provisions Let's Encrypt certs per subdomain.

### 2.3 Create Communication Channel App

> Do this BEFORE Phase 3 — you'll need the tokens for Phase 4.

**Slack (using manifest — recommended):**
1. Go to [api.slack.com/apps](https://api.slack.com/apps) → **Create New App** → **From a manifest**
2. Select the client's workspace
3. Switch to the **JSON** tab, paste the contents of `deploy/slack-app-manifest.json` — replace both `AGENT_NAME` values with the agent's name
4. Review permissions and create the app
5. **Generate App-Level Token:** Basic Information → App-Level Tokens → Generate Token → name it (e.g., "socket") → add `connections:write` scope → Generate (save the `xapp-...` token)
6. Install to workspace → save Bot Token (`xoxb-...`) from OAuth & Permissions page

> The manifest pre-configures: Socket Mode, all 13 bot scopes, all 4 event subscriptions, App Home messages tab, and always-online bot user. The only manual step is generating the app-level token (step 5) — Slack doesn't include these in manifests for security reasons.

**Slack (manual setup — if manifest doesn't work):**
<details>
<summary>Click to expand manual Slack app setup</summary>

1. Create app at [api.slack.com/apps](https://api.slack.com/apps) (one per client)
2. Enable **Socket Mode** → create app-level token with `connections:write`
3. Add bot scopes: `chat:write`, `channels:read`, `channels:history`, `groups:read`, `groups:write`, `groups:history`, `mpim:read`, `mpim:history`, `mpim:write`, `im:read`, `im:history`, `im:write`, `users:read`
4. Subscribe to bot events: `message.im`, `message.mpim`, `message.channels`, `message.groups`
5. **App Home** → enable "Allow users to send Slash commands and messages from the messages tab"
6. Install to workspace → save Bot Token (`xoxb-...`) and App Token (`xapp-...`)
</details>

**Telegram:** Create bot via @BotFather → save token. See [OpenClaw Telegram docs](https://docs.openclaw.ai/channels/telegram).

**WhatsApp:** Requires Meta Business account. See [OpenClaw WhatsApp docs](https://docs.openclaw.ai/channels/whatsapp).

**Discord:** Create bot in Developer Portal. See [OpenClaw Discord docs](https://docs.openclaw.ai/channels/discord).

---

## Phase 3: Deploy Agent (Automated)

**Goal:** Running container with personalized agent, healthy and ready for configuration.

**Owner:** Paolo

**Duration:** 10-15 minutes

### Run `deploy-client.sh`

```bash
cd ~/atlas-ea-agent

# Deploy (auto-assigns ports, creates ~/clients/<agent-name>/)
sg docker -c "bash deploy/deploy-client.sh path/to/intake-values.json"

# Options:
#   --image <tag>          Pin image version (default: latest)
#   --gateway-port <port>  Override auto-assigned port
#   --base-dir <path>      Client dir location (default: ~/clients)
#   --skip-dashboard       Skip dashboard instructions
```

### What `deploy-client.sh` Does (10 automated phases)

1. **Creates client directory** → `~/clients/<agent-name>/`
2. **Generates Docker Compose** → `docker-compose.yml` + `.env` with `CLIENT_` prefixed vars
3. **Pulls image + bootstraps** → `openclaw setup`, merges `config-defaults-security.json` + `config-defaults-features.json` into `openclaw.json`, patches gateway (mode, auth, Docker UI), optionally configures Gemini web search + OpenAI embedding keys from intake
4. **Overlays template** → `install-a.sh --force` installs:
   - 7 workspace identity templates (SOUL, AGENTS, USER, MEMORY, IDENTITY, TOOLS, HEARTBEAT)
   - 9 skills (7 client-facing + 2 ops, each with SKILL.md + skill.json)
   - brain/ scaffold (index.md, knowledge/ templates, projects/ routing file)
   - memory/ scaffold (decisions.md, patterns.md, corrections.md, people/ directory)
   - cron-manifest.json (central schedule source)
   - 2 databases (tasks.db, auth.db)
   - Executive Dashboard (source + build)
5. **Personalizes** → `generate-config.sh` (32+ token replacements, `register-crons.sh`, dashboard state)
6. **Starts container** → `docker compose up -d` + health check (waits up to 60s)
7. **Model config** → interactive if TTY, skipped otherwise (manual step)
8. **Cron registration** → runs `register-crons.sh` inside container via `docker compose exec` (automated)
9. **Channel setup** → prints instructions (manual step)
10. **Dashboard** → prints setup-dashboard.sh command (manual step)

### Verify Deployment

```bash
cd ~/clients/<agent-name>

# Container healthy?
sg docker -c "docker compose ps"

# Workspace loaded?
sg docker -c "docker compose exec openclaw-gateway head -3 /home/node/.openclaw/workspace/SOUL.md"

# brain/ scaffold exists?
sg docker -c "docker compose exec openclaw-gateway ls /home/node/.openclaw/workspace/brain/knowledge/"

# memory/ scaffold exists?
sg docker -c "docker compose exec openclaw-gateway ls /home/node/.openclaw/workspace/memory/"

# No leftover intake tokens?
sg docker -c "docker compose exec openclaw-gateway sh -c 'grep -r \"\\[EXECUTIVE_\" /home/node/.openclaw/workspace/*.md'"
# (should return nothing)

# Only v2 databases?
sg docker -c "docker compose exec openclaw-gateway ls /home/node/.openclaw/workspace/db/"
# Should show: tasks.db, auth.db (NOT meetings.db, people.db, learnings.db)
```

### Resource Usage Per Agent

| Metric | Value |
|--------|-------|
| RAM | ~350-380MB idle |
| CPU | ~0.01% idle |
| Disk | ~800MB |
| Ports | 3 (gateway, bridge, dashboard) |

### Production Config Defaults (auto-applied in Phase 3, step 3)

Two JSON files are deep-merged into `openclaw.json` after `openclaw setup`:

**`config-defaults-security.json`** — Safety baseline, rarely changes:
- `gateway.nodes.denyCommands` — blocks camera, screen record, calendar/contacts/reminders add
- `browser` — enabled, headless, no sandbox (for Docker)
- `session.dmScope` — `per-channel-peer` (isolates DM conversations per user)

**`config-defaults-features.json`** — Feature parity with Kai, evolves with OpenClaw releases:
- `agents.defaults.memorySearch` — hybrid search with MMR (lambda 0.7) + temporal decay (30-day half-life)
- `agents.defaults.compaction` — preserves 5 recent turns, memory flush on compaction
- `agents.defaults.heartbeat` — **disabled by default** (`every: "0m"`). All scheduled work is handled by crons. Enable only if a client has a specific use case that crons can't cover (rare).
- `tools.web.search` + `tools.web.fetch` — enabled (web browsing for research)
- `tools.sessions.visibility` — `all` (agent can see all session types)
- `commands` — native commands and skills auto-enabled
- `hooks.internal` — boot-md, bootstrap-extra-files, session-memory enabled

**QMD Memory Backend (configured in `config-defaults-features.json`):**
- Local GGUF embeddings (no external API call for indexing)
- Vector + BM25 hybrid search with reranking
- `memorySearch.extraPaths` includes `brain/` so knowledge vault content is indexed alongside working memory
- Temporal decay (30-day half-life) weights recent content higher

**Optional keys from intake (conditional, client-provided):**
- `GEMINI_API_KEY` → `plugins.entries.google.config.webSearch.apiKey` + `tools.web.search.provider: "google"` (client-provided, optional — enables Gemini web search with Google Search grounding)
- `OPENAI_API_KEY` → `agents.defaults.memorySearch.embedding` (client-provided, recommended — enables vector embeddings for hybrid memory search; falls back to keyword search without it)

---

## Phase 4: Manual Configuration

**Goal:** Model, channel adapter, and cron jobs configured.

**Owner:** Paolo (deployment) + Colin (API keys, channel tokens)

**Duration:** 15-20 minutes

### 4.1 Configure Model

The intake form collects the client's provider choice (`PROVIDER_CHOICE`), auth method (`AUTH_METHOD_*`), and model assignment (`MODEL_ASSIGNMENT`). The exported `intake-values.json` contains 5 model slots (`PRIMARY_MODEL`, `BACKGROUND_MODEL`, `HEARTBEAT_MODEL`, `COMPACTION_MODEL`, `FALLBACK_MODELS`) — either client-customized or atlas-optimized defaults.

`generate-config.sh` writes these into `openclaw.json` during deploy. After deploy, configure the auth credentials:

```bash
cd ~/clients/<agent-name>
sg docker -c "docker compose run --rm openclaw-cli configure"
```

In the wizard:
- **Gateway port:** accept default `18789` (internal port; Docker maps to external)
- **Provider:** match what the client chose (Anthropic, OpenAI, or both)
- **Auth:** OAuth (if client chose subscription) or API key (if client chose pay-per-use)
- **API key:** enter the key collected during config call (only if API key auth)

If the client uses **both** providers, run `configure` twice — once for each provider.

Then restart:
```bash
sg docker -c "docker compose restart openclaw-gateway"
```

**Model slots reference (from intake):**

| Slot | openclaw.json path | Used for |
|------|--------------------|----------|
| `PRIMARY_MODEL` | `agents.defaults.model.primary` | DM conversations, main session skills |
| `BACKGROUND_MODEL` | cron job `--model` flag | Isolated cron jobs (triage, news, security) |
| `HEARTBEAT_MODEL` | `agents.defaults.heartbeat.model` | Periodic check-ins |
| `COMPACTION_MODEL` | `agents.defaults.compaction.model` | Context compression |
| `FALLBACK_MODELS` | `agents.defaults.model.fallbacks` | Failover chain |

### 4.2 Add Channel Adapter

```bash
sg docker -c "docker compose run --rm openclaw-cli channels add --channel slack"
# (or: telegram, whatsapp, discord)
```

Enter bot token and app token when prompted. Then restart:
```bash
sg docker -c "docker compose restart openclaw-gateway"
```

### 4.3 Set Up Client Channel ID

During the manual config call with the client, collect the executive's platform user ID for message routing.

**Slack:**
1. Install the client Slack app in the client's workspace (client admin clicks "Allow")
2. Get the executive's Slack member ID (`UXXXXXXX`) → `EXECUTIVE_CHANNEL_ID`
3. Get the EA's Slack member ID (if applicable) → `EA_CHANNEL_ID`
4. Update these fields in the admin panel at `/admin` (Client Channel section)
5. Re-export `intake-values.json`, then re-run `generate-config.sh` and `register-crons.sh` inside the container

> **Default: executive's 1:1 DM.** All interactive workflows (SOD, EOD, Weekly Review, Meeting Prep) are delivered to the executive's DM with the agent. This requires only `EXECUTIVE_CHANNEL_ID` — no group DM setup needed at deploy time.
>
> **Optional: group DM upgrade.** If the client has an EA and wants a shared channel (exec + EA + agent), create the group DM post-deploy, update the session keys and targets in `register-crons.sh`, and re-register. This is a manual post-deploy step — not automated by `generate-config.sh`.
>
> These IDs are **not** collected from the client intake form — they require the Slack app to be installed first.

### 4.4 Register Cron Jobs (Automated)

Cron registration is **automated** by `deploy-client.sh` Phase 8. It runs `register-crons.sh` inside the container:

```bash
cd ~/clients/<agent-name>
sg docker -c "docker compose exec -T openclaw-gateway bash /home/node/.openclaw/workspace/register-crons.sh"
```

The script:
1. Clears all existing cron jobs (loops through `openclaw cron list --json`, removes each by ID)
2. Registers each enabled skill via `openclaw cron add` with IANA timezone (`--tz`)
3. Re-running is safe — idempotent (clear + re-register)

**Schedule source:** `register-crons.sh` is generated by `generate-config.sh` from `cron-manifest.json` (the central schedule definition in `core/cron/`). The manifest defines all 9 skills with their default schedules, session types, `lightContext` flags, delivery targets, and intake override keys.

**lightContext wiring:** Skills with `lightContext: true` in the manifest (inbox-triage, security-maintenance, atlas-health-check) run with stripped bootstrap context — only SKILL.md is loaded as primary context with on-demand file reads. This reduces token usage for execution-only tasks.

**Verify:**
```bash
sg docker -c "docker compose exec openclaw-gateway openclaw cron list"
```

**Manual trigger (testing):**
```bash
sg docker -c "docker compose exec openclaw-gateway openclaw cron run <job-id>"
```

### 4.5 Add Atlas Monitoring Adapter

The Atlas Slack adapter lets the agent report to the Atlas team. Atlas Slack tokens (`ATLAS_SLACK_APP_TOKEN`, `ATLAS_SLACK_BOT_TOKEN`) and `ATLAS_SLACK_CHANNEL_ID` should be filled in the admin panel **before deploy** so they're included in the exported `intake-values.json`.

**Pre-deploy setup (admin panel):**
1. Create a Slack app for this agent in the **Atlas workspace** using the manifest:
   - Go to [api.slack.com/apps](https://api.slack.com/apps) → **Create New App** → **From a manifest** → select **Atlas workspace**
   - Paste `deploy/slack-app-manifest.json` — set `AGENT_NAME` to `{Agent Name} - {Company}` (e.g., "Max - Acme Corp")
   - Generate App-Level Token: Basic Information → App-Level Tokens → add `connections:write` scope
2. Create `#client-{agent-name}` channel in Atlas workspace
3. Install app to Atlas workspace → save Bot Token (`xoxb-...`) and App Token (`xapp-...`)
4. Enter these in the admin panel (Atlas Slack section):
   - `ATLAS_SUPPORT_NAME` — Atlas team member managing this client
   - `ATLAS_SUPPORT_USER_ID` — that team member's Slack member ID (`U...`)
   - `ATLAS_SLACK_CHANNEL_ID` — the `#client-{name}` channel ID (`C...`)
   - `ATLAS_SLACK_APP_TOKEN` — `xapp-...`
   - `ATLAS_SLACK_BOT_TOKEN` — `xoxb-...`

**Post-deploy:** Add the Atlas Slack adapter to the running container:
```bash
sg docker -c "docker compose run --rm openclaw-cli channels add --channel slack"
# Enter Atlas workspace bot token + app token
sg docker -c "docker compose restart openclaw-gateway"
```

> Without `ATLAS_SLACK_CHANNEL_ID` in the intake, the Atlas Health Check and Security Audit
> cron jobs are silently skipped during cron registration.

**Two ops skills route to this channel automatically:**
- **Atlas Health Check** (6am) — cron status, DB health, memory usage, workspace integrity
- **Security Audit** (5am) — secrets permissions, credential scan, gateway auth, injection detection

**SLA:** Business hours only. All client issues acknowledged within 24 hours. Clients submit bugs/requests via the ticketing system (not Atlas Slack). Atlas Slack is for internal ops monitoring only.

### Verification Checklist
- [ ] Agent responds to DM with correct persona
- [ ] Client channel adapter connected
- [ ] Atlas Slack adapter connected (agent can post to `#client-{name}`)
- [ ] Cron jobs registered (`openclaw cron list` — check job count matches enabled skills)
- [ ] Atlas ops skills enabled (health check + security audit in cron list, targeting atlas channel)

---

## Phase 5: Integrations

**Goal:** All external services connected and verified.

**Owner:** Paolo + Client (for OAuth consent). Colin assists on client calls.

**Duration:** 20-30 minutes

### Google Calendar + Gmail (Required)

Google OAuth is handled automatically during deployment:

1. **During intake:** Client connects their Google account via the intake form's OAuth flow. They choose which permissions to grant (calendar read/write, gmail read/labels/send). The refresh token is stored in Supabase.
2. **During deploy:** `deploy-client.sh` Phase 5b reads `GOOGLE_REFRESH_TOKEN` from the exported intake JSON and writes credential files to the container's `~/.openclaw/secrets/` directory.
3. **Scope awareness:** If the client didn't grant `gmail.modify`, `generate-config.sh` automatically disables `inbox-triage` (which requires label management).

**Prerequisites (deploy host env vars):**
```bash
export ATLAS_GOOGLE_CLIENT_ID="your-atlas-gcp-client-id.apps.googleusercontent.com"
export ATLAS_GOOGLE_CLIENT_SECRET="your-atlas-gcp-client-secret"
```

**Verify:**
```bash
# Via TUI or DM: "What's on my calendar today?"
# Via TUI or DM: "Check my inbox"
```

**If client didn't complete OAuth during intake:**
```bash
# Manually create secrets inside container:
# 1. Run intake OAuth flow separately, get refresh token
# 2. Write files:
#    ~/.openclaw/secrets/google-credentials.json  (Atlas GCP client_id + client_secret)
#    ~/.openclaw/secrets/google-tokens.json        (client's refresh_token)
```

### Fathom (Optional — Meeting Debriefs)

1. Get API key from client
2. Store in workspace secrets directory
3. Test via TUI: "Check for recent meeting recordings"

> With v2 architecture, meeting debriefs write to `brain/meetings/debriefs/` as markdown files (indexed by QMD) and people insights to `memory/people/`. No meetings.db needed.

### Gmail Label Management (Inbox Triage)

Gmail label management is handled directly via Google API (gmail.modify scope). No separate Zapier integration needed — labels are applied by `scripts/google-api.sh` using the same OAuth token as read access. Ensure the client granted `gmail.modify` scope during intake (or re-auth via `scripts/google-reauth.sh`).

---

## Phase 6: Dashboard Access

**Goal:** Executive Dashboard live, authenticated, and accessible at a clean URL.

**Owner:** Paolo

**Duration:** 10-15 minutes

> **Architecture:** Dashboard runs on the host (not in container) and reads the bind-mounted
> workspace. Caddy reverse proxy provides subdomain routing with auto-SSL via Let's Encrypt.
> Each client gets: `{agent-name}.atlas-dashboards.com`

### 6.1 Run `setup-dashboard.sh`

```bash
# Run from the deployment VPS (not inside container)
bash ~/atlas-ea-agent/deploy/setup-dashboard.sh \
  ~/clients/<agent-name>/openclaw-home/.openclaw/workspace \
  <dashboard-port> \
  <agent-name>
```

> Dashboard port is printed by `deploy-client.sh` (e.g., 19102 for first agent).

**What this does:**
1. Sets `WORKSPACE_PATH` to bind-mounted workspace on host
2. Generates `SESSION_SECRET`, initializes `auth.db`, prompts for dashboard user accounts (email + password), seeds users
3. Creates Caddy config snippet and reloads Caddy
4. Rebuilds dashboard (`npm run build`)
5. Creates systemd service (auto-start, restart on failure, binds to `127.0.0.1:<port>`)

> **Auth is SQLite-based password auth** — users are seeded with email + bcrypt-hashed password at deploy time. No external OAuth dependency (no Auth.js/Google OAuth).

### 6.2 Caddy Config (auto-generated)

Written to `/etc/caddy/clients/{agent-name}.caddy`:
```
{agent-name}.atlas-dashboards.com {
    reverse_proxy localhost:{dashboard-port}
}
```

Caddy auto-provisions a Let's Encrypt cert for the subdomain on first request.

### 6.3 Dashboard Features (v2)

The dashboard reads directly from the v2 workspace:
- **Big Three** — top executive priorities (from brain/knowledge/big-three-goals.md)
- **Today's Focus + Sacred Six** — task board (from tasks.db)
- **Meeting Debriefs** — file-based, reads from `brain/meetings/debriefs/` directory
- **Brain CRUD** — browse/edit brain/ knowledge vault files directly from dashboard
- **KPIs + Hours Saved** — metric tracking
- **Reports** — SOD/EOD/weekly reports

### 6.4 Post-Setup

1. Test login from a non-VPS device with the seeded credentials
2. Verify dashboard shows client branding (company name, agent name)
3. Verify task data loads correctly
4. Verify brain/ files are browsable

### Verification Checklist
- [ ] Dashboard loads at public URL
- [ ] Email/password login works with seeded credentials
- [ ] Dashboard shows client branding
- [ ] Brain CRUD page shows knowledge vault files
- [ ] Meeting debriefs page loads (even if empty)

---

## Phase 7: Smoke Test

**Goal:** Everything works end-to-end before handoff.

**Owner:** Paolo

**Duration:** 15 minutes

| Test | How | Expected |
|------|-----|----------|
| Agent responds | DM: "Hello" | Responds with EA personality |
| Calendar | "What's on my calendar today?" | Shows today's meetings |
| Gmail | "Check my inbox" | Shows unread/flagged |
| SOD Report | "Run the Start of Day Report" | Full morning briefing |
| Task creation | "Add a task: Test deployment" | Task created in tasks.db |
| brain/ scaffold | DM: "What's in the knowledge vault?" | Agent references brain/knowledge/ files |
| memory/ scaffold | DM: "What key decisions are tracked?" | Agent references memory/decisions.md |
| Dashboard loads | Visit public URL | Renders with client branding |
| Brain CRUD | Navigate to brain page | Knowledge files browsable |
| Cron schedule | Check cron list | All jobs scheduled correctly |
| DM delivery | Trigger a cron manually | Report appears in exec's DM |

**If something fails:** fix before proceeding. Never hand off a broken agent.

---

## Phase 8: Handoff & Training

**Goal:** Client and EA know how to use the agent.

**Owner:** Colin

**Duration:** 30-45 minutes (video call)

**Attendees:** Client + EA + Colin

### Agenda

1. **Live Demo (15 min)** — Agent DMs, SOD report walkthrough, dashboard tour
2. **EA Training (15 min)** — How EA interacts, what's automatic, how to flag issues
3. **Setting Expectations (10 min)** — What's automatic vs interactive, response times
4. **Support & Contact (5 min)** — How to reach Atlas, check-in schedule

### Post-Handoff

| Item | Owner | Deadline |
|------|-------|----------|
| Send handoff summary email | Colin | Same day |
| Schedule Day 3 check-in | Colin | Same day |
| Schedule Week 1 review | Colin | Same day |
| Add client to monitoring checklist | Paolo | Same day |

---

## Phase 9: Go-Live & Week 1

**Goal:** Agent delivering value, issues caught early.

**Owner:** Colin (client relationship) + Paolo (technical monitoring)

### Day 1
- [ ] SOD report fired and delivered *(Paolo monitors)*
- [ ] Inbox triage ran *(Paolo monitors)*
- [ ] No errors in container logs *(Paolo checks)*
- [ ] Ping client: "How was the morning briefing?" *(Colin)*

### Day 3 Check-In (15 min call)
- Reports — too much detail? Not enough?
- Schedule right? SOD/EOD timing?
- Integrations working?
- EA finding the agent useful?

### Week 1 Review (15 min call)
- Overall — is this helpful?
- Most valuable skill?
- Anything missing?
- Schedule/preference changes?

---

## Container Management Cheat Sheet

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

# Connect TUI
sg docker -c "docker compose run --rm openclaw-cli tui --token <gateway-token>"
# (token is in .env file: grep CLIENT_GATEWAY_TOKEN .env)

# Configure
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

# Cleanup (DESTRUCTIVE — removes all client data)
sg docker -c "docker compose down"
sg docker -c "docker run --rm -v $(pwd)/openclaw-home/.openclaw:/data alpine sh -c 'rm -rf /data/*'"
rm -rf ~/clients/<agent-name>
```

---

## Troubleshooting

| Issue | Check |
|-------|-------|
| Container won't start | `docker compose logs openclaw-gateway` — config error? port conflict? |
| Port conflict | Check `.env` for `CLIENT_GATEWAY_PORT`. `ss -tlnp \| grep <port>` |
| Permission denied (Docker) | Use `sg docker -c "..."` or re-login after adding to docker group |
| Agent not responding | Container healthy? Model configured? Channel connected? |
| Config invalid | `docker compose exec openclaw-gateway cat /home/node/.openclaw/openclaw.json` — check for invalid keys |
| Gateway start blocked | Config needs `gateway.mode=local` — deploy script should set this automatically |
| File permission errors | Run: `docker run --rm -v <config-dir>:/data alpine chmod -R a+rwX /data` |
| Cron jobs not firing | `openclaw cron list` — jobs registered? Schedule + timezone correct? Channel connected? |
| `--no-deliver` error | Only valid with `--session isolated`. Main session jobs use `NO_REPLY` pattern instead. |
| Duplicate cron jobs | Re-run `register-crons.sh` — it clears all existing jobs first. Check with `openclaw cron list`. |
| brain/ scaffold missing | Re-run `install-a.sh --force` — Phase 6 creates brain/ and memory/ directories |
| QMD not indexing brain/ | Check `memorySearch.extraPaths` in `openclaw.json` includes `brain/` |
| Dashboard won't load | `systemctl status executive-dashboard` — service running? Port correct? |
| Dashboard auth failing | `.env.local` has SESSION_SECRET? Users seeded in auth.db? (`sqlite3 db/auth.db "SELECT email FROM users"`) |
| Meeting debriefs not showing | Check `brain/meetings/debriefs/` directory exists and has `.md` files |

### Zen Deployment Lessons (from Mar 12 deploy)

1. **Always verify brain/ scaffold after install-a.sh** — missing directories cause silent skill failures
2. **cron-manifest.json must be in workspace root** — `register-crons.sh` reads it from there, not from the package
3. **lightContext skills need SKILL.md to be self-contained** — they don't get bootstrap context, so the skill file must include all necessary instructions
4. **Dashboard file-based meeting routes need the directory to exist** — create `brain/meetings/debriefs/` even if empty
5. **QMD extraPaths must be relative to workspace** — use `brain/` not absolute paths
6. **Memory scaffold files (decisions.md, patterns.md, corrections.md) should be pre-populated with headers** — empty files confuse the agent
7. **Test cron registration BEFORE channel adapter** — cron failures are easier to debug without channel complications
8. **auth.db must exist before setup-dashboard.sh** — install-a.sh creates it from auth.sql schema

---

## Appendix A: Client Communication Templates

### Pre-Deployment Email

```
Subject: Your AI Executive Assistant — Next Steps

Hi [Name],

Great chatting today! Here's what happens next:

1. Channel Setup — We'll need to install a [Slack/Telegram] bot in your workspace.
   We'll walk you through it on a quick call.

2. Google Access — 10-minute call to connect your Calendar and Gmail
   (you just click "Allow").

3. Go Live — Your agent will be up within 48 hours of completing setup.

Questions? Reply here or reach out anytime.

— [Atlas team member]
```

### Post-Handoff Email

```
Subject: Your AI EA is Live!

Hi [Name],

[Agent name] is up and running!

What happens automatically:
- Morning briefing at [time] every weekday
- End of day report at [time] Mon-Thu
- Inbox triage twice daily
- Meeting prep before your meetings
- Weekly review on Fridays
- Knowledge audit on Fridays (keeps workspace current)

How to interact:
- DM [agent name] on [channel] anytime
- Ask about calendar, tasks, inbox, or anything
- "Add a task: [description]" to create tasks

Executive Dashboard:
- [Dashboard URL]

Support:
- Day 3 check-in: [date/time]
- Week 1 review: [date/time]
- Issues? Contact [support contact]

— [Atlas team member]
```

---

## Appendix B: Role Assignments (Validation Phase)

> Current team for validation phase. Will scale once offer is validated and go-to-market ready.

| Role | Owner | Responsibilities |
|------|-------|-----------------|
| Sales + Client Relationship | Colin | Discovery call, intake form, manual config (API keys/tokens), handoff, go-live, ongoing client contact |
| Intake Validation + PM | Russ | Validates intake completeness, project manages deployment queue, tracks timelines |
| Deployment + Infrastructure | Paolo | `deploy-client.sh`, VPS management, manual config, integrations, dashboard, monitoring, technical troubleshooting |
| Technical Escalation | Colin | Complex bugs, architecture decisions, feature requests |

---

## Appendix C: Decision Log

| # | Decision | Rationale |
|---|----------|-----------|
| 1 | Docker containers on Atlas VPS | Scalable, isolated, easy to upgrade. ~15 agents per 8GB VPS. |
| 2 | `CLIENT_` prefixed env vars | Avoids conflicts with host OpenClaw environment variables. |
| 3 | Model config stays manual | Requires API key input — can't be automated safely. |
| 4 | Channel app creation semi-automated | Slack manifest (`deploy/slack-app-manifest.json`) pre-configures scopes, events, and Socket Mode. Only app-level token generation remains manual. Telegram/WhatsApp/Discord still manual. |
| 5 | Caddy reverse proxy for dashboard | Subdomain routing (`{name}.atlas-dashboards.com`), auto-SSL via Let's Encrypt, scales to dozens of clients per VPS. Replaces Tailscale Funnel (port limits, odd URLs). |
| 6 | Email/password for dashboard auth | Users seeded at deploy time via bcryptjs. No external OAuth dependency. Simple, self-contained. |
| 7 | Official OpenClaw Docker image | No custom Dockerfiles — pin version tags for stability. |
| 8 | Host bind mounts for persistence | Data survives container restart + image upgrade. |
| 9 | Automated cron via `register-crons.sh` | Generated from `cron-manifest.json`. `openclaw cron add` CLI with IANA `--tz` flag. No manual step, DST handled automatically. |
| 10 | Per-skill `skill.json` metadata | Schedule defaults, delivery, session type, `lightContext` flag alongside each SKILL.md. Adding a skill = adding a folder. |
| 11 | Split config defaults (security + features) | Security config rarely changes (deny list, sandbox). Features config evolves with OpenClaw releases (memory, compaction, heartbeat). Separate files for clean auditing. |
| 12 | Heartbeat disabled | All scheduled work is handled by crons (SOD, EOD, inbox triage, etc.). Heartbeat runs in the main session which no client uses — it just burns tokens with no value. Enable only on explicit client request with a clear use case. |
| 13 | Atlas monitoring via existing workspace | Per-client Slack app (isolated) in Atlas workspace. Dedicated health check cron → `#client-{name}`. No routing framework — simple. |
| 14 | Business hours SLA, 24hr response | Client bugs/requests via separate ticketing system. Atlas Slack is internal ops only. |
| 15 | DM-first delivery, group DM optional | Deploy routes all client-facing crons to the exec's 1:1 DM by default. Only requires `EXECUTIVE_CHANNEL_ID`. Group DM (exec + EA + agent) is configured manually post-deploy if wanted — reduces deploy failures from missing channel IDs. |
| 16 | Markdown-first architecture (v2) | brain/ + memory/ replace meetings.db, people.db, learnings.db. QMD indexes everything. Simpler to maintain, easier for agent to read/write, better for knowledge retrieval. |
| 17 | Central cron-manifest.json | Single source of truth for all skill schedules. `generate-config.sh` reads this to produce `register-crons.sh`. Eliminates schedule drift between skill.json and actual registration. |

---

## Appendix D: Port Allocation

| Agent # | Gateway | Bridge | Dashboard |
|---------|---------|--------|-----------|
| 1 | 19100 | 19101 | 19102 |
| 2 | 19110 | 19111 | 19112 |
| 3 | 19120 | 19121 | 19122 |
| N | 19100+(N-1)*10 | +1 | +2 |

`deploy-client.sh` auto-assigns ports. Override with `--gateway-port`.

**Security:** All gateway and bridge ports bind to `127.0.0.1` only (not `0.0.0.0`). This prevents public internet exposure since Docker's `-p` flag bypasses UFW. Ports remain accessible via Tailscale and localhost (Caddy reverse proxy).

---

*This playbook is our deployment standard (v4.0 — v2 architecture). Markdown-first workspace: brain/ knowledge vault + memory/ working memory, only tasks.db + auth.db. 9 skills (7 client-facing including knowledge-audit + 2 ops). Cron schedules from cron-manifest.json with lightContext wiring. QMD backend with local GGUF embeddings. Dashboard with brain CRUD + file-based meetings, SQLite password auth. Intake form v2: 8-section client form → admin review → export.*
