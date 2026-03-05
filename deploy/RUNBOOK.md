# Atlas EA Agent — Deployment Runbook

> Step-by-step guide for deploying an AI Executive Assistant to a client.
> Version A: SQLite + local Executive Dashboard on a single VPS.

*Last updated: 2026-03-04*

---

## Pre-Deployment Checklist

Before starting, confirm:

- [ ] Client's communication channel decided (Slack recommended, Discord or Telegram also supported)
- [ ] Client's executive profile info collected (or ready to collect during onboarding)
- [ ] Atlas team member assigned for deployment (~2 hours)
- [ ] Anthropic API key ready (Claude Sonnet + Opus access)

---

## Step 0: Provision the VPS

> Your EA agent needs a server that runs 24/7. This is where the agent lives, works, and stays online even when the client's laptop is off.

### 0a. Get a VPS from Hostinger

1. Go to: **[https://hostinger.com/vps](https://hostinger.com/vps)** <!-- Replace with Atlas affiliate link when available -->
2. Select the **KVM2 plan** — 2 vCPU, 8GB RAM, 100GB SSD ($6.99/month)
3. Choose **yearly billing** for the best price
4. Choose a **US-based server location** (Phoenix or Dallas recommended) — prevents websites from flagging the agent's browser as suspicious
5. Complete purchase. Login details arrive by email.

> 💡 **Why Hostinger KVM2?** After testing multiple providers, this is the best value for running OpenClaw: enough RAM for the agent + dashboard + browser, 100GB for logs and databases, and reliable uptime. The KVM2 plan is the minimum recommended spec.

### 0b. Install the Operating System

1. Log in to your Hostinger dashboard → VPS section
2. Click **OS and Panel Settings** on your new server
3. Select **Ubuntu 24.04 LTS** (NOT the latest 25.x — use the LTS version for stability)
4. Hostinger generates a root password — **save it immediately**
5. Wait ~5 minutes for the OS to finish installing

### 0c. Connect to the VPS

**Option A: Hostinger Terminal (quickest to start)**
- In the Hostinger dashboard, click the **Terminal** button
- You'll see a black screen with a blinking cursor — this is normal

**Option B: SSH from your computer**
```bash
ssh root@<your-vps-ip>
```

> ⚠️ **Terminal tip:** `Ctrl+C` in a terminal does NOT copy — it cancels the running command. To copy/paste in terminal: highlight text → right-click → Copy. To paste: `Ctrl+Shift+V`.

### 0d. Create a Dedicated User

Don't run the agent as root. Create a dedicated user:

```bash
# Create agent user with home directory
adduser openclaw-agent
# Follow prompts to set password — SAVE IT

# Give it sudo access (needed for systemd services)
usermod -aG sudo openclaw-agent

# Switch to the new user
su - openclaw-agent
```

### 0e. Install System Dependencies

```bash
# Update system packages
sudo apt update && sudo apt upgrade -y

# Install required tools
sudo apt install -y curl wget git jq sqlite3 build-essential

# Install Node.js 22 (LTS)
curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash -
sudo apt install -y nodejs

# Verify versions
node --version    # Should show v22.x
npm --version     # Should show 10.x
sqlite3 --version # Should show 3.x
```

### 0f. Install and Configure Tailscale

> Tailscale creates a private, encrypted tunnel between your computer and the server. Without it, the server is exposed on the public internet. With it, only authorized devices can connect.

```bash
# Install Tailscale
curl -fsSL https://tailscale.com/install.sh | sh

# Start and authenticate
sudo tailscale up

# A URL will appear — open it in your browser, log in to Tailscale, and approve the device
# Once approved, get your Tailscale IP:
tailscale ip -4
# SAVE THIS IP — you'll use it to access the dashboard and gateway
```

**On your computer:**
1. Install Tailscale from [tailscale.com](https://tailscale.com)
2. Log in with the same account
3. Your VPS should appear as a connected device

**Tag the device in Tailscale ACL:**

If your Tailscale network uses ACL tags (recommended), add the `tag:agent` tag to the new VPS:
1. Go to Tailscale admin console → **Machines**
2. Click the `···` menu on the new VPS → **Edit ACL tags**
3. Add `tag:agent`
4. Make sure your ACL policy allows `tag:workstation` → `tag:agent` on at least ports `22` (SSH), `3000` (gateway), and `18801` (dashboard)

> ⚠️ Without the correct ACL tag, your workstation won't be able to SSH or access any services on the VPS — connections will hang silently.

### 0g. Configure Firewall

```bash
# Enable firewall — only allow SSH and Tailscale
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow ssh
sudo ufw allow in on tailscale0
sudo ufw enable
```

> This locks the server down so only Tailscale-connected devices can access the agent's gateway and dashboard. The gateway and dashboard ports (18789, 18801) are only reachable via Tailscale — not the public internet.

---

## Step 1: Set Up Communication Channel

> ⚠️ Do this BEFORE installing OpenClaw — the `openclaw init` wizard asks for your bot token and app token.

### Slack (Recommended)
1. Create a Slack app at [api.slack.com/apps](https://api.slack.com/apps)
2. Enable **Socket Mode** (left sidebar → Socket Mode → toggle ON, create an app-level token with `connections:write` scope)
3. Add bot scopes under **OAuth & Permissions** → Bot Token Scopes:
   - `chat:write` — send messages
   - `channels:read`, `channels:history` — read public channels
   - `groups:read`, `groups:write` — read/write private channels
   - `mpim:read`, `mpim:history`, `mpim:write` — group DMs (required for interactive workflows)
   - `im:read`, `im:history`, `im:write` — direct messages
   - `users:read` — identify who's messaging
4. Enable **Event Subscriptions** (left sidebar) → Subscribe to bot events:
   - `message.im` — DM messages
   - `message.mpim` — group DM messages
   - `message.channels` — public channel messages (if needed)
   - `message.groups` — private channel messages (if needed)
5. **App Home** (left sidebar) → toggle ON: **"Allow users to send Slash commands and messages from the messages tab"**
6. **Install App** to workspace → note the Bot Token (`xoxb-...`) and App Token (`xapp-...`)

> ⚠️ If you skip step 5, users will see "Sending messages to this app has been turned off" when trying to DM the bot.

### Discord / Telegram
- Follow OpenClaw docs for channel setup
- Note the bot token and channel IDs

---

## Step 2: Install OpenClaw

```bash
# Install OpenClaw (official installer)
curl -fsSL https://openclaw.ai/install.sh | bash

# Initialize — follow the prompts
openclaw init

# Start the gateway
openclaw gateway start
```

**During `openclaw init`:**
- Select your AI model provider (Anthropic recommended for EA Agent)
- Enter your API key
- Set a gateway password — **save it**
- Choose your messaging channel and enter the tokens from Step 1

Verify: `openclaw status` should show the gateway running and Slack ON/OK.

**Test:** DM the bot on Slack — it should respond. If not, check `openclaw logs --follow`.

---

## Step 3: Install EA Agent Package

```bash
# Get the EA agent package onto the VPS
cd ~
git clone https://github.com/colin-atlas/atlas-ea-agent.git

# Run the installer
cd atlas-ea-agent
bash deploy/install-a.sh
```

> If the repo is private and git isn't authenticated on the VPS, clone it on your local machine and copy it over:
> ```bash
> scp -r ~/atlas-ea-agent <agent-user>@<tailscale-ip>:~/
> ```

**What this does:**
- Creates workspace directory structure
- Copies workspace templates (SOUL.md, USER.md, COMPANY.md, etc.)
- Installs 8 skills
- Copies helper scripts (google-api.sh, fathom-api.sh, learnings.sh, tasks.sh)
- Initializes SQLite databases (tasks.db, meetings.db, people.db, learnings.db)
- Sets up second brain templates

---

## Step 4: Configure Group DM & Advanced Settings

> Skip this step if not setting up group DM workflows yet. You can come back to this later.

```bash
# Group DM support
openclaw config set slack.dm.groupEnabled true
openclaw config set slack.dm.groupChannels '["CHANNEL_ID_HERE"]'

# Cross-session messaging (required for group DM workflows)
openclaw config set tools.sessions.visibility all

# Default model (Opus recommended for CoS workflows)
openclaw config set model "anthropic/claude-opus-4-6"

# Restart to apply
openclaw gateway restart
```

**To set up the Group DM:**
1. In Slack: New Message → add executive + EA + bot
2. Send a message to create the DM
3. Get the channel ID from the URL (starts with `C` or `G`)
4. Run the config commands above with the channel ID

---

## Step 5: Run Onboarding

> **⚠️ Path 2 (Hybrid):** If Atlas Ops has already set up the VPS and integrations, skip to "Start a conversation with the agent" below. The wizard will handle everything.
>
> **⚠️ Ordering note:** If using Google Calendar/Gmail integrations, complete Step 6 (Set Up Integrations) BEFORE Step 5 (Run Onboarding). The wizard may use calendar data during setup.

Start a conversation with the agent. It will run the onboarding wizard from `SKILL.md`:

1. Agent collects executive profile (name, role, timezone, work style)
2. Agent collects company context (name, mission, goals)
3. Agent asks about integrations (Google, Fathom, Zapier)
4. Agent asks about channels and schedule preferences
5. Agent writes `intake-values.json`
6. Agent runs `generate-config.sh` to populate all templates
7. Agent registers cron jobs

**Or run manually:**
```bash
# If you've pre-filled intake-values.json:
bash deploy/generate-config.sh intake-values.json
```

---

## Step 6: Set Up Integrations

### Google Calendar + Gmail (Required for SOD, EOD, Inbox Triage, Meeting Prep)
1. Create Google Cloud project with Calendar API + Gmail API enabled
2. Create OAuth2 credentials (desktop app type)
3. Run the OAuth flow to get refresh token
4. Store tokens at `~/.openclaw/secrets/google-oauth-tokens.json`

### Fathom (Optional — Meeting Debrief skill)
1. Get API key from Fathom dashboard
2. Store at `~/.openclaw/secrets/fathom-api-key`

### Zapier MCP (Optional — Inbox Triage auto-labeling)
1. Set up Zapier MCP server with Gmail label actions
2. Configure mcporter: `mcporter config add zapier ...`

---

## Step 7: Set Up Executive Dashboard (Optional)

```bash
bash deploy/setup-dashboard.sh
```

**What this does:**
- Copies dashboard source to `projects/mission-control/`
- Applies theme from `.env.local` (org name, colors)
- Runs `npm install` + `npm run build`
- Creates systemd service on port 18801
- Dashboard accessible via Tailscale: `http://<tailscale-ip>:18801`

**Accessing the Dashboard:**

The dashboard listens on `localhost:18801` and is only reachable via Tailscale. Two options:

*Option A: SSH tunnel (recommended)*
```bash
ssh -L 18801:localhost:18801 <agent-user>@<tailscale-ip>
# Then open: http://localhost:18801
```

*Option B: Direct Tailscale access*
If your device is on the same Tailnet, open `http://<tailscale-ip>:18801` directly. This works if the VPS firewall allows port 18801 on the `tailscale0` interface (it should if you followed Step 0g).

**Customize branding:**
```bash
# Edit projects/mission-control/.env.local
NEXT_PUBLIC_APP_NAME=Executive Dashboard
NEXT_PUBLIC_ORG_NAME=Client Company Name

# Rebuild
cd projects/mission-control && npm run build
sudo systemctl restart mission-control
```

---

## Step 8: Verify Cron Jobs

```bash
# Check cron jobs are registered
openclaw cron list
```

Expected jobs (Version A default):

| Job | Schedule | Session | Model | Delivery |
|-----|----------|---------|-------|----------|
| Start of Day Report | Weekday mornings | main | Primary (Opus) | Group DM |
| End of Day Report | Mon-Thu evenings | main | Primary (Opus) | Group DM |
| Weekly Review | Friday evening | main | Primary (Opus) | Group DM |
| Meeting Prep | Weekday 3pm (tomorrow's cal) | main | Primary (Opus) | Group DM |
| Meeting Debrief | Every 30min biz hours | main | Primary (Opus) | Group DM |
| Context Check | 11am + 2pm weekdays | main | Primary (Opus) | Group DM |
| Inbox Triage (AM) | Weekday mornings | isolated | Sonnet | Silent |
| Inbox Triage (PM) | Weekday afternoons | isolated | Sonnet | Silent |
| Second Brain Update | Saturday | isolated | Sonnet | Silent |
| Security Maintenance | Daily | isolated | Sonnet | Silent |

> **Group DM jobs** use `sessions_send` to relay to the group DM session. They inherit the session's primary model (Opus by default). **Isolated jobs** run independently with their own model.

---

## Step 9: Smoke Test

1. **DM the agent** — verify it responds with EA personality
2. **Ask "what's on my calendar today"** — verify Google Calendar integration
3. **Check inbox triage** — verify Gmail read access
4. **Trigger a manual SOD** — "Run the Start of Day Report"
5. **Check Executive Dashboard** — verify it loads at the configured port
6. **Mark a task complete** from the dashboard — verify DB write works

---

## Post-Deployment

- [ ] Schedule a 15-min check-in with client after first full day
- [ ] Monitor first SOD and EOD for completeness
- [ ] Verify cron jobs fire on schedule (check `openclaw cron runs <job-id>`)
- [ ] Confirm alerts surface correctly in Executive Dashboard
- [ ] Note any customization requests for Layer 3 adjustments

---

## Troubleshooting

| Issue | Check |
|-------|-------|
| Agent not responding | `openclaw status` — gateway running? |
| Cron jobs not firing | `openclaw cron list` — jobs enabled? Schedule correct for timezone? |
| SOD/EOD empty | Google OAuth tokens valid? `scripts/google-api.sh calendar-today` works? |
| Dashboard 404 | Service running? `systemctl status mission-control` |
| Inbox triage failing | Gmail API enabled? Zapier MCP configured? Timeout sufficient (180s)? |
| Meeting debrief empty | Fathom API key set? Recent meetings in Fathom? |

---

## Time Estimates

| Phase | Time |
|-------|------|
| VPS setup + OpenClaw install | 30 min |
| EA Agent install + onboarding | 20 min |
| Channel setup (Slack) | 15 min |
| Google OAuth setup | 20 min |
| Executive Dashboard | 10 min |
| Smoke test + verification | 15 min |
| **Total** | **~2 hours** |

---

*For questions or issues, escalate to the Atlas engineering team.*
