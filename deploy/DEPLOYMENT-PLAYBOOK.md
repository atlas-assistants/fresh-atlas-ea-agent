# Atlas EA Agent — Deployment Playbook

> Internal Atlas team playbook for deploying an AI Executive Assistant to a client.
> Single deployment flow: Intake Form → Deploy → Integrations → Dashboard → Go-Live.

*Version: 2.0.0 | Updated: 2026-03-06*

---

## Quick Reference

| Phase | Owner | Duration | Depends On |
|-------|-------|----------|------------|
| 0. Intake & Context Extraction | Sales + Client | 30-45 min | Client signed |
| 1. Internal Prep | Atlas Ops | 15 min | Intake form complete |
| 2. VPS & Infrastructure | Atlas Ops | 30 min | Client VPS purchased |
| 3. Agent Install & Config | Atlas Ops | 30 min | VPS ready + intake data |
| 4. Integrations | Atlas Ops + Client | 20-30 min | Agent installed |
| 5. Dashboard Access | Atlas Ops | 15 min | Agent + integrations live |
| 6. Smoke Test | Atlas Ops | 15 min | Everything configured |
| 7. Handoff & Training | Atlas CS + Client + EA | 30-45 min | Smoke test passed |
| 8. Go-Live & Week 1 | Atlas CS | Ongoing | Handoff complete |
| **Total** | | **~3 hours** (spread across 1-2 days) | |

---

## Phase 0: Intake & Context Extraction

**Goal:** Collect everything needed to deploy the agent. No follow-up data-chasing.

**Who:** Sales (Edward/Colin) + Client (executive) + Client's EA (if assigned)

**Duration:** 30-45 minutes

### Context Sources

The `intake-values.json` can come from:
1. **Discovery call** — Sales fills the intake form during a guided conversation (default)
2. **Existing EA second brain** — Map client's existing docs (Google Docs, Notion) to intake format
3. **Web intake form** *(future)* — Client fills out interactive form → auto-generates JSON

### Discovery Call Question Script

Use as a guided conversation, not an interrogation. Fill the intake form as you go.

**Executive Profile:**
- "What's your full name and title?"
- "Where are you based? What timezone?"
- "How do you prefer updates — bullet points, detailed summaries, or something else?"
- "How do you make decisions? Options with trade-offs, or a single recommendation?"
- "What name would you like for your AI assistant?"

**Company Context:**
- "Give me the one-liner on what [company] does."
- "What's the company mission?"
- "Key people — direct reports, co-founders, board?"
- "Website?"

**Goals & Challenges:**
- "Top 2-3 goals right now?"
- "Biggest time drain that shouldn't be?"
- "Key projects underway?"

**Human EA:**
- "Who's your EA? Name and timezone?"
- "How do they currently communicate with you?"
- "What does the EA handle that the AI might help with?"

**Tools & Integrations:**
- "Google Workspace (Calendar + Gmail)?" *(required for most skills)*
- "Fathom or another meeting recorder?" *(needed for meeting debriefs)*
- "Which messaging platform — Slack, Telegram, WhatsApp, or Discord?" *(Slack recommended)*

**Schedule Preferences:**
- "What time do you start your day? Wrap up?"
- "Morning briefing at [7am their time]?"
- "End of day wrap at [4pm their time]?"
- "Weekends or strictly weekdays?"

### Post-Call Deliverables

| Item | Owner | Deadline |
|------|-------|----------|
| Completed `intake-values.json` | Sales rep | Same day |
| Internal handoff note to Ops | Sales rep | Same day |
| Client confirmation email with next steps | Sales rep | Same day |
| VPS setup instructions sent to client | Sales rep | Same day |

### Intake Form → `intake-values.json`

See `deploy/onboarding-intake.json` for the full schema. The discovery call maps to:

| Intake Section | Discovery Call Section |
|----------------|----------------------|
| `executive` | Executive Profile |
| `company` | Company Context |
| `agent` | Executive Profile ("what name?") |
| `ea` | Human EA |
| `goals` | Goals & Challenges |
| `channel` | Tools & Integrations ("Slack/Telegram/WhatsApp?") |
| `integrations` | Tools & Integrations |
| `schedule` | Schedule Preferences |

Example: `examples/intake-values-example.json`

---

## Phase 1: Internal Prep

**Goal:** Verify we have everything before touching infrastructure.

**Owner:** Atlas Ops (Silas)

**Duration:** 15 minutes

### Checklist

- [ ] `intake-values.json` complete — all required fields filled
- [ ] Client has purchased VPS (Hostinger KVM2 recommended — 2 vCPU, 8GB RAM, 100GB SSD)
- [ ] Client has shared VPS root credentials (secure channel only — NOT Slack or email)
- [ ] Anthropic API key ready (Atlas-managed or client-provided)
- [ ] Channel decision confirmed (Slack / Telegram / WhatsApp / Discord)
- [ ] If Slack: client workspace admin available to approve bot installation
- [ ] If Fathom: client has API key ready
- [ ] Deployment scheduled — Ops has a 2-hour block

### Go / No-Go

All required items checked → proceed. Missing items → follow up. **Do not start with gaps.**

---

## Phase 2: VPS & Infrastructure

**Goal:** Server ready for agent installation.

**Owner:** Atlas Ops

**Duration:** 30 minutes

### 2.1 Provision VPS

If the client hasn't set up the VPS yet:

1. **Purchase** — Hostinger KVM2 ($6.99/month), US server location (Phoenix or Dallas)
2. **OS** — Ubuntu 24.04 LTS (NOT 25.x — use LTS for stability)
3. **Save root password immediately**

### 2.2 Connect & Create User

```bash
ssh root@<vps-ip>

# Create dedicated user (never run agent as root)
adduser openclaw-agent
usermod -aG sudo openclaw-agent
su - openclaw-agent
```

### 2.3 Install System Dependencies

```bash
sudo apt update && sudo apt upgrade -y
sudo apt install -y curl wget git jq sqlite3 build-essential

# Node.js 22 LTS
curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash -
sudo apt install -y nodejs

# Verify
node --version    # v22.x
npm --version     # 10.x
```

### 2.4 Install Tailscale

```bash
curl -fsSL https://tailscale.com/install.sh | sh
sudo tailscale up
# Open the URL in browser → approve device
tailscale ip -4   # SAVE this IP
```

**Tag the device** in Tailscale admin → Machines → Edit ACL tags → add `tag:agent`

Ensure ACL allows `tag:workstation` → `tag:agent` on ports: `22` (SSH), `18789` (gateway), `18801` (dashboard)

### 2.5 Configure Firewall

```bash
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow ssh
sudo ufw allow in on tailscale0
sudo ufw enable
```

### 2.6 Set Up Communication Channel

> Do this BEFORE installing OpenClaw — `openclaw init` asks for tokens.

**Slack:**
1. Create app at [api.slack.com/apps](https://api.slack.com/apps)
2. Enable **Socket Mode** → create app-level token with `connections:write`
3. Add bot scopes: `chat:write`, `channels:read`, `channels:history`, `groups:read`, `groups:write`, `mpim:read`, `mpim:history`, `mpim:write`, `im:read`, `im:history`, `im:write`, `users:read`
4. Subscribe to bot events: `message.im`, `message.mpim`, `message.channels`, `message.groups`
5. **App Home** → enable "Allow users to send Slash commands and messages from the messages tab"
6. Install to workspace → save Bot Token (`xoxb-...`) and App Token (`xapp-...`)

**Telegram:** Follow [OpenClaw Telegram docs](https://docs.openclaw.ai/channels/telegram) — create bot via @BotFather, get token.

**WhatsApp:** Follow [OpenClaw WhatsApp docs](https://docs.openclaw.ai/channels/whatsapp) — requires Meta Business account.

**Discord:** Follow [OpenClaw Discord docs](https://docs.openclaw.ai/channels/discord) — create bot in Discord Developer Portal.

### 2.7 Install OpenClaw

```bash
npm install -g openclaw
openclaw init    # Follow prompts: provider, API key, channel, gateway password
openclaw gateway start
```

**Verify:** `openclaw status` → gateway running, channel connected.
**Test:** DM the bot → should respond.

### Verification Checklist
- [ ] `openclaw status` shows gateway running
- [ ] VPS accessible via Tailscale IP
- [ ] Firewall active (`sudo ufw status`)
- [ ] Bot responds to test DM

---

## Phase 3: Agent Install & Configuration

**Goal:** EA Agent deployed, personalized with client data, crons registered.

**Owner:** Atlas Ops

**Duration:** 30 minutes

### 3.1 Install EA Agent Template

```bash
cd ~
git clone https://github.com/colin-atlas/atlas-ea-agent.git
cd atlas-ea-agent
bash deploy/install-a.sh
```

> If repo is private: clone locally and `scp -r` to the VPS.

This copies: workspace templates, 10 skills, helper scripts, SQLite databases, Executive Dashboard (built automatically).

### 3.2 Personalize with Client Data

```bash
# Upload the intake form to the VPS
scp intake-values.json openclaw-agent@<tailscale-ip>:~/atlas-ea-agent/

# Run config generator
bash deploy/generate-config.sh intake-values.json
```

This populates: USER.md, COMPANY.md, SOUL.md, MEMORY.md, AGENTS.md, cron config, dashboard theme, `.env.local`.

### 3.3 Set Up Group DM (Interactive Workflows)

All interactive workflows (SOD, EOD, Weekly Review, Meeting Prep, Meeting Debrief) are delivered to a group conversation containing the executive, the EA, and the bot.

**Slack:**
1. Open Slack → New Message → add: executive, EA, and bot
2. Send a message to create the group DM
3. Get channel ID from URL (`CXXXXXXX` portion)
4. Configure:
   ```bash
   openclaw config set dm.groupEnabled true
   openclaw config set dm.groupChannels '["CHANNEL_ID"]'
   openclaw config set tools.sessions.visibility all
   openclaw config set model "anthropic/claude-opus-4-6"
   ```
5. Update AGENTS.md with the real channel ID (replace `[GROUP_DM_CHANNEL_ID]`)

**Other channels:** Set up equivalent group conversation per platform docs.

### 3.4 Register Cron Jobs

```bash
# Agent registers crons on first boot, or manually:
openclaw cron add < generated-cron-config.json
```

**Expected jobs:**

| Job | Schedule | Model | Delivery |
|-----|----------|-------|----------|
| Start of Day | Weekday mornings | Opus | Group DM |
| End of Day | Mon-Thu evenings | Opus | Group DM |
| Weekly Review | Friday evening | Opus | Group DM |
| Meeting Prep | Weekday 3pm | Opus | Group DM |
| Meeting Debrief | Every 30min biz hours | Opus | Group DM |
| Context Check | 11am + 2pm weekdays | Opus | Group DM |
| Inbox Triage (AM/PM) | Weekday morning/afternoon | Sonnet | Silent |
| Second Brain Update | Saturday | Sonnet | Silent |
| Security Maintenance | Daily | Sonnet | Silent |

### 3.5 Restart Gateway

```bash
openclaw gateway restart
```

### Verification Checklist
- [ ] `ls ~/.openclaw/workspace/` shows all workspace files
- [ ] USER.md contains correct executive info
- [ ] COMPANY.md contains correct company info
- [ ] `openclaw cron list` shows expected jobs
- [ ] Skills directory has all skills
- [ ] Agent responds with correct name/personality

---

## Phase 4: Integrations

**Goal:** All external services connected and verified.

**Owner:** Atlas Ops + Client (for OAuth consent)

**Duration:** 20-30 minutes

### Google Calendar + Gmail (Required)

1. Create Google Cloud project (or use client's existing one)
2. Enable Calendar API + Gmail API
3. Create OAuth2 credentials (desktop app type)
4. Run OAuth flow — **requires client to click "Allow"** (screen share or send URL)
5. Store tokens at `~/.openclaw/secrets/google-oauth-tokens.json`

**Verify:**
```bash
scripts/google-api.sh calendar-today   # Shows today's meetings
scripts/google-api.sh gmail-unread     # Shows unread count
```

### Fathom (Optional — Meeting Debriefs)

1. Get API key from client
2. Store at `~/.openclaw/secrets/fathom-api-key`
3. Test: `scripts/fathom-api.sh recent`

### Zapier MCP (Optional — Inbox Triage Auto-Labeling)

1. Help client set up Zapier MCP server with Gmail label actions
2. Configure: `mcporter config add zapier ...`

---

## Phase 5: Dashboard Access

**Goal:** Executive Dashboard live, authenticated, and accessible.

**Owner:** Atlas Ops

**Duration:** 15 minutes

**Prerequisite:** `install-a.sh` already copied and built the dashboard (Phase 3).

```bash
bash deploy/setup-dashboard.sh
```

**What this does:**
1. Configures Auth.js (generates `NEXTAUTH_SECRET`, prompts for Google OAuth creds + allowed emails)
2. Sets up Tailscale Funnel (`tailscale funnel --bg 18801`) for public HTTPS access
3. Rebuilds dashboard with auth config
4. Creates systemd service (auto-start, restart on failure)

**Post-setup:**
- Add the redirect URI to Google OAuth client: `https://<funnel-url>/api/auth/callback/google`
- Test login from a non-VPS device
- Verify only allowlisted emails can sign in

### Verification Checklist
- [ ] Dashboard loads at Funnel URL
- [ ] Google OAuth login works
- [ ] Non-allowlisted emails are rejected
- [ ] Dashboard shows client branding
- [ ] `systemctl status executive-dashboard` shows active

---

## Phase 6: Smoke Test

**Goal:** Everything works end-to-end before handoff.

**Owner:** Atlas Ops

**Duration:** 15 minutes

| Test | How | Expected |
|------|-----|----------|
| Agent responds | DM: "Hello" | Responds with EA personality |
| Calendar | "What's on my calendar today?" | Shows today's meetings |
| Gmail | "Check my inbox" | Shows unread/flagged |
| SOD Report | "Run the Start of Day Report" | Full morning briefing |
| Task creation | "Add a task: Test deployment" | Task created in DB |
| Dashboard loads | Visit Funnel URL | Renders with client branding |
| Dashboard data | Check tasks page | Test task visible |
| Cron schedule | `openclaw cron list` | All jobs scheduled correctly |
| Group DM | Send message in group DM | Agent responds |

**If something fails:** fix before proceeding. Never hand off a broken agent.

---

## Phase 7: Handoff & Training

**Goal:** Client and EA know how to use the agent.

**Owner:** Atlas CS (Cesar)

**Duration:** 30-45 minutes (video call)

**Attendees:** Client + EA + Atlas CS

### Agenda

**1. Live Demo (15 min)**
- Agent responding in DMs
- Walk through a SOD report
- Executive Dashboard tour (tasks, reports, calendar view)
- Key commands: "What's on today?", "Add a task", "Check my inbox"

**2. EA Training (15 min)**
- How the EA interacts with the agent (DM vs group)
- What the agent sends automatically (SOD, EOD, inbox triage, meeting prep)
- How to flag issues: "Hey [agent], that summary is wrong"
- How to escalate to Atlas

**3. Setting Expectations (10 min)**
- What's automatic vs what needs their input
- Response times (seconds for DMs, crons on schedule)
- First week: Atlas monitors closely, adjusts based on feedback

**4. Support & Contact (5 min)**
- How to reach Atlas for issues
- Upcoming check-in schedule

### Post-Handoff

| Item | Owner | Deadline |
|------|-------|----------|
| Send handoff summary email | Atlas CS | Same day |
| Schedule Day 3 check-in | Atlas CS | Same day |
| Schedule Week 1 review | Atlas CS | Same day |
| Add client to monitoring checklist | Atlas Ops | Same day |

---

## Phase 8: Go-Live & Week 1

**Goal:** Agent delivering value, issues caught early.

**Owner:** Atlas CS (Cesar) + Atlas Ops for technical issues

### Day 1
- [ ] SOD report fired and delivered
- [ ] Inbox triage ran
- [ ] No errors in `openclaw gateway logs`
- [ ] Ping client: "How was the morning briefing?"

### Day 3 Check-In (15 min call)
- Reports — too much detail? Not enough?
- Schedule right? SOD/EOD timing?
- Integrations working?
- EA finding the agent useful?

### Day 5
- [ ] All cron jobs have fired at least once
- [ ] No recurring errors
- [ ] Client has interacted with agent
- [ ] EA has used agent at least once

### Week 1 Review (15 min call)
- Overall — is this helpful?
- Most valuable skill?
- Anything missing?
- Schedule/preference changes?

### Post-Week 1
- [ ] Update client record with config changes
- [ ] Move to standard monitoring (weekly → monthly)
- [ ] Note feature requests or custom skill opportunities

---

## Troubleshooting

| Issue | Check |
|-------|-------|
| Agent not responding | `openclaw status` — gateway running? Channel connected? |
| Cron jobs not firing | `openclaw cron list` — enabled? Schedule correct for timezone? |
| SOD/EOD empty | Google OAuth tokens valid? `scripts/google-api.sh calendar-today` works? |
| Dashboard won't load | `systemctl status executive-dashboard` — service running? |
| Dashboard auth failing | `.env.local` has GOOGLE_CLIENT_ID/SECRET? Redirect URI added to Google? |
| Inbox triage failing | Gmail API enabled? Zapier MCP configured? |
| Meeting debrief empty | Fathom API key set? Recent meetings exist? |
| Tailscale Funnel 404 | `tailscale funnel status` — running? Port correct? |
| Group DM not working | `dm.groupEnabled` true? `dm.groupChannels` has correct ID? `sessions.visibility` = all? |

---

## Appendix A: Client Communication Templates

### Pre-Deployment Email

```
Subject: Your AI Executive Assistant — Next Steps

Hi [Name],

Great chatting today! Here's what happens next:

1. VPS Setup — We need a small server for your agent.
   [Link to VPS setup instructions]
   Once ready, share login details with us securely.

2. Google Access — We'll schedule a 10-minute call to connect your
   Calendar and Gmail (you just click "Allow").

3. [Channel] Setup — [Platform-specific instructions]

Timeline: Once we have VPS access, your agent will be live within 48 hours.

Questions? Reply here or reach out anytime.

— [Atlas team member]
```

### Post-Handoff Email

```
Subject: Your AI EA is Live! 🎉

Hi [Name],

[Agent name] is up and running!

📋 What happens automatically:
- Morning briefing at [time] every weekday
- End of day report at [time] Mon-Thu
- Inbox triage twice daily
- Meeting prep before your meetings
- Weekly review on Fridays

💬 How to interact:
- DM [agent name] on [channel] anytime
- Ask about calendar, tasks, inbox, or anything
- "Add a task: [description]" to create tasks

📊 Executive Dashboard:
- [Funnel URL]

📞 Support:
- Day 3 check-in: [date/time]
- Week 1 review: [date/time]
- Issues? Contact [support contact]

Welcome to the future of executive support!

— [Atlas team member]
```

---

## Appendix B: Role Assignments

| Role | Default | Backup | Responsibilities |
|------|---------|--------|-----------------|
| Sales / Intake | Edward | Colin | Discovery call, intake form, next-steps email |
| Deployment / Ops | Silas | Colin | VPS, agent install, integrations, dashboard, smoke test |
| Client Success | Cesar | Colin | Handoff, training, Week 1, ongoing relationship |
| Technical Escalation | Colin | — | Complex bugs, architecture, feature requests |

---

## Appendix C: Decision Log

| # | Decision | Rationale |
|---|----------|-----------|
| 1 | Single deployment path | Simpler than 3 paths. Intake form handles context extraction pre-deployment. |
| 2 | Client owns VPS | Their infrastructure, their data. Clean liability. |
| 3 | Google OAuth requires live call | Can't be automated — client clicks "Allow" on screen share. |
| 4 | Channel app creation stays manual | Each client needs their own Slack app / Telegram bot. |
| 5 | Tailscale Funnel for dashboard access | Auto-SSL, no open ports, no extra software. |
| 6 | Auth.js for dashboard auth | Google OAuth + email allowlist. Simple, secure. |

---

*This playbook is our deployment standard. Update as we learn from each deployment.*
