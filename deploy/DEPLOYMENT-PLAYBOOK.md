# Atlas EA Agent — Deployment Playbook

> Internal Atlas team playbook for deploying an AI Executive Assistant to a client.
> This is the operations manual — not a client-facing doc.
> Technical steps reference the RUNBOOK. This doc covers the full lifecycle.

*Created: 2026-03-03 | Status: Draft v1.2.0-alpha*

---

## Quick Reference

| Phase | Owner | Duration | Depends On | Path |
|-------|-------|----------|------------|------|
| 0. Discovery Call | Edward/Colin + Client | 30-45 min | Client interest | Path 1 only |
| 1. Internal Prep | Atlas Ops (Silas) | 15 min | Discovery call complete (P1) or client signed (P2) | All |
| 2. VPS & Infrastructure | Atlas Ops | 30 min | Client VPS payment | All |
| 3A. Agent Install & Full Config | Atlas Ops | 30 min | VPS ready + intake data | Path 1 |
| 3B. Agent Install Only | Atlas Ops | 15 min | VPS ready | Path 2 |
| 4. Integrations | Atlas Ops + Client | 20-30 min | Agent installed | All |
| 3.5. Onboarding Wizard | Client + Agent | 30-60 min | Integrations done | Path 2 |
| 5. Smoke Test | Atlas Ops | 15 min | Integrations done + config complete | All |
| 6. Handoff & Training | Atlas CS (Cesar) + Client + EA | 30-45 min | Smoke test passed | All |
| 7. Go-Live & Week 1 | Atlas CS | Ongoing | Handoff complete | All |
| **Total deployment time (Path 1)** | | **~3-4 hours** (spread across 1-3 days) | | Path 1 |
| **Total deployment time (Path 2)** | | **~2-3 hours** (spread across 1-2 days) | | Path 2 |

---

## Deployment Paths

Three ways to deploy the Atlas EA Agent, depending on client type and how context is extracted.

---

### Path 1: Full-Service (Atlas handles everything)

> White-glove deployment. Atlas extracts context, configures everything, client just shows up to the handoff.

- **Context extraction:** Atlas extracts via discovery call OR imports from client's existing EA second brain docs OR client fills out web intake form (future)
- **Infra setup:** Atlas Ops handles VPS, OpenClaw, Tailscale, integrations
- **Agent config:** Atlas Ops runs `generate-config.sh` with pre-filled `intake-values.json` — the onboarding wizard is NOT used
- **Best for:** New clients, clients who want white-glove setup, any client where we want quality control over the initial config
- **Phases used:** 0 → 1 → 2 → 3A → 4 → 5 → 6 → 7

#### Context Extraction Sources (Path 1)

For Path 1, the `intake-values.json` can come from any of these sources:

1. **Discovery call** — Sales fills the intake form during the call (current method). See Phase 0.
2. **Existing EA second brain** — If the client's EA already has second brain docs (Google Docs, Notion, etc.), Atlas can map those docs to `intake-values.json` manually or with agent assistance. Use this when onboarding an existing Atlas EA client.
3. **Web intake form** *(future)* — Client fills out an interactive web form → auto-generates `intake-values.json` → stored in deployment CRM. Not yet built; document here for when it's ready.

Regardless of source, the result is the same: a fully populated `intake-values.json` before deployment begins.

---

### Path 2: Hybrid (Atlas deploys, client personalizes)

> Atlas handles all infrastructure. The client meets their agent and uses it to set up their own profile via the onboarding wizard.

- **Context extraction:** Client does the onboarding wizard directly with their newly deployed agent
- **Infra setup:** Atlas Ops handles VPS, OpenClaw, Tailscale, integrations
- **Agent config:** The agent's onboarding wizard guides the client through context extraction → writes `intake-values.json` → runs `generate-config.sh`
- **Best for:** Existing clients with EAs (deploy fast, let them personalize), clients who want to interact with their agent from day one
- **Phases used:** 1 → 2 → 3B → 4 → Wizard (Phase 3.5) → 5 → 6 → 7
- **Key difference from Path 1:** Phase 0 (discovery call) is skipped. Phase 3 installs the agent but does NOT run `generate-config.sh`. After integrations are set up, the client messages their agent and the onboarding wizard (SKILL.md Phase 1–5) handles context extraction and configuration.

---

### Path 3: DIY (Self-service)

> Client deploys and configures themselves, using the RUNBOOK and onboarding wizard.

- **Context extraction:** Client does the onboarding wizard
- **Infra setup:** Client follows RUNBOOK.md independently
- **Agent config:** The onboarding wizard handles everything
- **Best for:** Technical clients, future self-serve tier
- **⚠️ Not actively offered** — this path exists as documentation for when self-serve is a product tier. Do not direct clients here without explicit approval.
- **Phases used:** Client follows RUNBOOK.md independently → Onboarding Wizard

---

## Phase 0: Discovery Call

> **Path 1 only.** Path 2 skips this — context is extracted via the onboarding wizard after deployment.

**Goal:** Collect everything we need to deploy the agent. No follow-up data-chasing.

**Who's on the call:** Edward or Colin (sales) + Client (executive) + Client's EA (if assigned)

**Duration:** 30-45 minutes

### Agenda

1. **Overview** (5 min) — What they're getting, how it works, what to expect
2. **Executive Profile** (10 min) — Who they are, how they work
3. **Company Context** (5 min) — What the company does, team, goals
4. **Integrations & Tools** (10 min) — What they use, what we connect
5. **Preferences & Schedule** (5 min) — When reports run, channel choice
6. **Next Steps** (5 min) — Timeline, what they need to do

### Discovery Call Question Script

Use this as a guided conversation, not an interrogation. Fill in the intake form as you go.

#### Executive Profile
- "What's your full name and title?"
- "Where are you based? What timezone?"
- "How do you prefer to get updates — bullet points, detailed summaries, or something else?"
- "How do you usually make decisions? Do you like seeing options with trade-offs, or do you want a single recommendation?"
- "What name would you like for your AI assistant?" *(suggest a few if they're unsure)*

#### Company Context
- "Give me the one-liner on what [company] does."
- "What's the company mission or north star?"
- "Who are the key people I should know about — direct reports, co-founders, board members?"
- "What's the website?"

#### Goals & Challenges
- "What are your top 2-3 goals right now?"
- "What's the biggest thing eating your time that shouldn't be?"
- "Any key projects underway?"

#### Human EA
- "Who's your EA? What's their name and timezone?"
- "How do they currently communicate with you — Slack, email, text?"
- "What does the EA handle today that the AI agent might help with?"

#### Tools & Integrations
- "Do you use Google Workspace (Calendar + Gmail)?" *(required for most skills)*
- "Do you use Fathom or another meeting recorder?" *(needed for meeting debriefs)*
- "Do you want the agent on Slack, Discord, or Telegram?" *(Slack recommended)*
- "Any other tools we should know about?"

#### Schedule Preferences
- "What time do you start your day? When do you typically wrap up?"
- "Morning briefing — would you want that at [7am their time]?"
- "End of day wrap — [4pm their time] work?"
- "Do you work weekends or strictly weekdays?"

### Post-Call Deliverables

| Item | Owner | Deadline |
|------|-------|----------|
| Completed intake form (`intake-values.json`) | Sales rep | Same day |
| Internal handoff note to Ops | Sales rep | Same day |
| Client confirmation email with next steps | Sales rep | Same day |
| VPS setup instructions sent to client | Sales rep | Same day |

### Intake Form Mapping

The discovery call maps directly to `onboarding-intake.json`. Fill these during the call:

| Intake Section | Discovery Call Section |
|----------------|----------------------|
| `executive` | Executive Profile questions |
| `company` | Company Context questions |
| `agent` | Executive Profile ("what name?") |
| `ea` | Human EA questions |
| `goals` | Goals & Challenges questions |
| `channel` | Tools & Integrations ("Slack/Discord/Telegram?") |
| `integrations` | Tools & Integrations ("Google? Fathom? Zapier?") |
| `skills` | Default all on; disable based on integration gaps |
| `schedule` | Schedule Preferences |

---

## Phase 1: Internal Prep

**Goal:** Verify we have everything and the client has done their part.

**Owner:** Atlas Ops (Silas)

**Duration:** 15 minutes

### Checklist

- [ ] Intake form complete — all required fields filled *(Path 1 only; skip for Path 2 — wizard handles this later)*
- [ ] Client has purchased VPS (Hostinger KVM2 recommended)
  - If not: send them the VPS setup link with instructions (RUNBOOK Step 0a-0b)
  - Atlas does NOT purchase the VPS — it's the client's infrastructure
- [ ] Client has shared VPS root credentials with Atlas (secure channel only)
- [ ] Anthropic API key ready (Atlas-managed or client-provided — per agreement)
- [ ] Channel decision confirmed (Slack/Discord/Telegram)
- [ ] If Slack: client workspace admin available to approve bot installation
- [ ] If Fathom: client has API key ready
- [ ] Deployment scheduled — Ops has a 2-hour block

### Go/No-Go

All required items checked → proceed to Phase 2.
Missing items → follow up with client. Do not start deployment with gaps.

---

## Phase 2: VPS & Infrastructure Setup

**Goal:** Server ready for agent installation.

**Owner:** Atlas Ops

**Duration:** 30 minutes

**Reference:** RUNBOOK Steps 0c through 0g + Step 1

### Steps

1. **SSH into client VPS** using provided root credentials
2. **Create dedicated user** (`openclaw-agent` or client-preferred name)
3. **Install system dependencies** (Node.js 22, git, jq, sqlite3, build tools)
4. **Install and configure Tailscale**
   - Authenticate under Atlas's Tailscale account (or client's — decision per client)
   - Record the Tailscale IP → add to client record
5. **Configure firewall** (UFW — deny all incoming except SSH + Tailscale)
6. **Install OpenClaw** (`npm install -g openclaw`)
7. **Run `openclaw init`**
   - AI provider: Anthropic
   - API key: as determined
   - Gateway password: generate and save to client record
   - Channel: as selected

### Verification
- [ ] `openclaw status` shows gateway running
- [ ] VPS accessible via Tailscale IP
- [ ] Firewall active (`sudo ufw status`)
- [ ] Non-root user created and working

### Security Notes
- **Never store client VPS credentials in Slack or email** — use a password manager
- **Root password should be changed** after initial setup
- **SSH key auth** preferred over password auth if client is technical

---

## Phase 3A: Agent Install & Full Configuration *(Path 1)*

> **Path 1 only.** Complete install + config using pre-filled intake data from the discovery call or other context extraction source. Skip this phase for Path 2 — use Phase 3B instead.

**Goal:** EA Agent deployed, fully configured with client data, crons registered.

**Owner:** Atlas Ops

**Duration:** 30 minutes

**Reference:** RUNBOOK Steps 2 + 4

### Steps

1. **Clone EA Agent package** to VPS
   ```bash
   git clone https://github.com/colin-atlas/atlas-ea-agent.git
   cd atlas-ea-agent
   ```

2. **Run installer**
   ```bash
   bash deploy/install-a.sh
   ```

3. **Upload completed intake form**
   - Copy the filled `intake-values.json` to the VPS

4. **Run config generator**
   ```bash
   bash deploy/generate-config.sh intake-values.json
   ```
   This populates: USER.md, COMPANY.md, SOUL.md, MEMORY.md, AGENTS.md, cron config, dashboard theme

5. **Review generated files** — spot-check USER.md and COMPANY.md for accuracy

6. **Register cron jobs** — agent does this on first boot, or manually via `openclaw cron add`

7. **Restart gateway** to pick up new workspace files
   ```bash
   openclaw gateway restart
   ```

### Verification
- [ ] `ls ~/.openclaw/workspace/` shows all workspace files
- [ ] USER.md contains correct executive info
- [ ] COMPANY.md contains correct company info
- [ ] `openclaw cron list` shows expected jobs
- [ ] Skills directory has all 8 skills

---

## Phase 3B: Agent Install Only *(Path 2)*

> **Path 2 only.** Install the agent with template files — do NOT run `generate-config.sh`. The client will configure the agent themselves via the onboarding wizard (Phase 3.5) after integrations are set up.

**Goal:** EA Agent installed and running with default template files. Agent is reachable but not yet personalized.

**Owner:** Atlas Ops

**Duration:** 15 minutes

**Reference:** RUNBOOK Step 2

### Steps

1. **Clone EA Agent package** to VPS
   ```bash
   git clone https://github.com/colin-atlas/atlas-ea-agent.git
   cd atlas-ea-agent
   ```

2. **Run installer**
   ```bash
   bash deploy/install-a.sh
   ```
   The installer copies template workspace files. USER.md, COMPANY.md, SOUL.md will contain placeholder values — this is expected.

3. **Do NOT run `generate-config.sh`** — templates stay as-is. The onboarding wizard will handle this after integrations are set up.

4. **Register cron jobs** — agent does this on first boot, or manually via `openclaw cron add`
   - Cron jobs will be templated (generic names). They will be updated after wizard completes.

5. **Restart gateway**
   ```bash
   openclaw gateway restart
   ```

### Verification
- [ ] `ls ~/.openclaw/workspace/` shows all workspace template files
- [ ] Gateway is running (`openclaw status`)
- [ ] Agent is reachable via channel (send a DM — it should respond, even if generic)
- [ ] `openclaw cron list` shows jobs (template state is fine)

### ⚠️ Note
Do not send the client the "agent is ready" message yet. Complete Phase 4 (Integrations) first. The client will meet their agent in Phase 3.5 after integrations are set up.

---

## Phase 4: Integration Setup

**Goal:** All external services connected and verified.

**Owner:** Atlas Ops + Client (for OAuth consent)

**Duration:** 20-30 minutes

### Google Calendar + Gmail (Required)

**What Atlas does:**
1. Create Google Cloud project in client's Google account (or guide client through it)
2. Enable Calendar API + Gmail API
3. Create OAuth2 credentials (desktop app type)
4. Run OAuth flow on VPS to get tokens

**What the client does:**
- Grant OAuth consent (they click "Allow" in their browser)
- This requires a brief screen share or sending them a URL to authorize

**Verification:**
```bash
scripts/google-api.sh calendar-today   # Should show today's meetings
scripts/google-api.sh gmail-unread     # Should show unread count
```

### Communication Channel

**Slack (recommended):**

**What Atlas does:**
1. Create Slack app in client's workspace (need workspace admin)
2. Configure Socket Mode, add bot scopes
3. Install app to workspace
4. Add bot token + app token to OpenClaw config
5. Create channels: `#daily-reporting`, `#meeting-debriefs`, `#meeting-prep`
6. Invite bot to all channels

**What the client does:**
- Approve Slack app installation (workspace admin)
- Invite the bot to any private channels if needed

**Verification:**
- Send a test DM to the bot — should respond
- Bot appears in all configured channels

### Group DM Setup (Required for Interactive Workflows)

All interactive workflows (SOD, EOD, Weekly Review, Meeting Prep, Meeting Debrief) are delivered to a Slack Group DM containing the executive, the EA, and the bot. This must be configured before go-live.

**Steps:**

1. **Create the Group DM in Slack**
   - Open Slack → New Message → add: executive, EA, and the bot user
   - Send an opening message so the DM is created and saved
   - This creates an MPIM (Multi-Party Instant Message) channel

2. **Get the MPIM Channel ID**
   - Open the group DM in Slack web
   - The channel ID appears in the URL: `https://app.slack.com/client/TXXXXXXX/CXXXXXXX`
   - The `CXXXXXXX` portion is the channel ID (starts with `C` for group DMs, or `G` for group chats on some plan types)
   - Or: use the Slack API `conversations.list` method filtered by `mpim` type

3. **Add to OpenClaw config**
   ```bash
   # In openclaw config, add the group channel ID to the allowlist
   # dm.groupChannels: ["[MPIM_CHANNEL_ID]"]
   openclaw config set slack.dm.groupChannels '["[MPIM_CHANNEL_ID]"]'
   ```

4. **Enable required settings**
   ```bash
   openclaw config set tools.sessions.visibility all
   openclaw config set slack.dm.groupEnabled true
   ```

5. **Update AGENTS.md** with the group DM channel ID
   - In the generated AGENTS.md, find `[GROUP_DM_CHANNEL_ID]` and replace with the actual ID
   - Also update the session key reference: `agent:main:slack:group:[channel_id_lowercase]`

6. **Verify**
   - Send a test message in the group DM: "Hello [agent name]"
   - Agent should respond (it's in the group DM, so it sees all messages)
   - Confirm the agent can post to the group DM via message tool: `action=send, channel=slack, target=[CHANNEL_ID]`

**Verification:**
- [ ] Group DM exists with executive + EA + bot
- [ ] Channel ID recorded in client record
- [ ] `tools.sessions.visibility` set to `all`
- [ ] `slack.dm.groupEnabled` set to `true`
- [ ] AGENTS.md updated with real channel ID
- [ ] Test message + response confirmed in group DM

### Fathom (Optional)

**What Atlas does:**
1. Get API key from client
2. Store at `~/.openclaw/secrets/fathom-api-key`
3. Test: `scripts/fathom-api.sh recent`

### Zapier MCP (Optional)

**What Atlas does:**
1. Help client set up Zapier MCP server with Gmail label actions
2. Configure mcporter on VPS

---

## Phase 3.5: Onboarding Wizard *(Path 2 only)*

> **Path 2 only.** Runs after Phase 4 (Integrations). This is where the client meets their agent and fills in their profile — replacing the discovery call + manual config of Path 1.

**Goal:** Client completes the onboarding wizard, which extracts their context and runs `generate-config.sh` to personalize the agent.

**Owner:** Client (guided by the agent)

**Duration:** 30–60 minutes

**Reference:** SKILL.md (onboarding-wizard skill), Phases 1–5

### How It Works

The agent ships with an onboarding wizard skill that detects when workspace files are still in template state and kicks off a structured onboarding flow. The wizard guides the client through context extraction, then writes `intake-values.json` and runs `generate-config.sh` automatically.

### Atlas Ops Steps

1. **Confirm integrations are live** — Google + Slack (or chosen channel) must be working before sending the client to the wizard. The wizard may use calendar data as part of the flow.

2. **Notify the client** — Let them know their agent is ready and they should DM it to get started. Send a short briefing note:
   > "Your agent is live! DM [agent name] on Slack to get started. It'll walk you through a quick setup — about 30 minutes. You don't need to prepare anything."

3. **Do not interfere** — The wizard runs entirely between the client and the agent. Atlas does not need to be present. Check in after the client completes it.

### What the Client Does

1. **DM the agent** on Slack (or configured channel)
2. The agent detects unconfigured template files and initiates the onboarding wizard
3. The wizard runs through context extraction (executive profile, company context, goals, schedule preferences, etc.)
4. The agent writes `intake-values.json` and runs `generate-config.sh`
5. The agent confirms completion and the client is done

### Post-Wizard Verification (Atlas Ops)

After the client reports the wizard is complete:

- [ ] USER.md contains real executive info (not placeholder text)
- [ ] COMPANY.md contains real company info
- [ ] `openclaw cron list` shows jobs with correct schedule
- [ ] Agent responds with correct name and personality in DM
- [ ] Proceed to Phase 5 (Smoke Test)

---

## Phase 5: Smoke Test

**Goal:** Verify every component works end-to-end before handing off to the client.

**Owner:** Atlas Ops

**Duration:** 15 minutes

**Reference:** RUNBOOK Step 8 + POST-DEPLOY-CHECKLIST

### Smoke Test Checklist

| Test | Command / Action | Expected Result | ✅ |
|------|-----------------|-----------------|---|
| Agent responds | DM the agent: "Hello" | Responds with EA personality | |
| Calendar access | "What's on my calendar today?" | Shows today's meetings | |
| Gmail access | "Check my inbox" | Shows unread/flagged emails | |
| SOD Report | "Run the Start of Day Report" | Generates full morning briefing | |
| EOD Report | "Run the End of Day Report" | Generates full EOD summary | |
| Task creation | "Add a task: Test deployment" | Task appears in DB | |
| Dashboard loads | Visit `http://<tailscale-ip>:18801` | Dashboard renders with client branding | |
| Dashboard data | Check tasks page on dashboard | Test task visible | |
| Cron schedule | `openclaw cron list` | All enabled jobs scheduled correctly | |
| Meeting debrief | Only if Fathom enabled | Check for recent meetings | |

### If Something Fails
- Check RUNBOOK troubleshooting table
- Fix before proceeding — never hand off a broken agent
- Document the issue and fix for future deployments

---

## Phase 6: Handoff & Training

**Goal:** Client and their EA know how to use the agent and what to expect.

**Owner:** Atlas CS (Cesar)

**Duration:** 30-45 minutes (video call)

**Attendees:** Client (executive) + Client's EA + Atlas CS

### Handoff Call Agenda

#### 1. Live Demo (15 min)
- Show the agent responding in their channel (Slack DM)
- Walk through a SOD report — explain each section
- Show the Executive Dashboard — tasks, reports, calendar view
- Show how to ask the agent things: "What's on today?", "Add a task", "Check my inbox"

#### 2. EA Training (15 min)
- How the EA interacts with the agent (DM vs channel)
- What the EA can ask the agent to do (create tasks, check calendar, draft summaries)
- What the agent sends automatically (SOD, EOD, inbox triage, meeting prep)
- How to flag issues ("Hey [agent name], that meeting summary is wrong")
- How to escalate to Atlas if something breaks

#### 3. Setting Expectations (10 min)
- **What the agent does automatically:** Daily reports, inbox triage, meeting prep/debrief, weekly review
- **What the agent needs from them:** Respond to reports, mark tasks done, keep calendar updated
- **What the agent can't do (yet):** Send emails on their behalf, book meetings, access CRM
- **Response times:** Agent responds in seconds for DMs. Cron reports run on schedule.
- **First week:** Atlas monitors closely, adjusts cron times and report content based on feedback

#### 4. Support & Contact (5 min)
- How to reach Atlas for issues (Slack channel? Email? Dedicated support contact?)
- What counts as urgent vs can-wait
- Upcoming check-in schedule

### Post-Handoff

| Item | Owner | Deadline |
|------|-------|----------|
| Send handoff summary email | Atlas CS | Same day |
| Schedule Day 3 check-in | Atlas CS | Same day |
| Schedule Week 1 review | Atlas CS | Same day |
| Add client to monitoring checklist | Atlas Ops | Same day |

---

## Phase 7: Go-Live & Week 1 Monitoring

**Goal:** Ensure the agent is delivering value and catch any issues early.

**Owner:** Atlas CS (Cesar) + Atlas Ops (Silas) for technical issues

### Day 1

- [ ] Verify SOD report fired and delivered
- [ ] Verify inbox triage ran
- [ ] Check agent logs for errors: `openclaw gateway logs`
- [ ] Ping client: "How was the morning briefing? Any adjustments?"

### Day 3 Check-In (15 min call)

- How are the reports? Too much detail? Not enough?
- Is the schedule right? (SOD too early/late? EOD timing?)
- Any integrations not working?
- How is the EA finding the agent? Any friction?
- Adjust cron schedules, skill configs, or report format as needed

### Day 5

- [ ] All cron jobs have fired at least once (check `openclaw cron runs <job-id>`)
- [ ] No recurring errors in logs
- [ ] Client has interacted with the agent at least a few times
- [ ] EA has used the agent at least once

### Week 1 Review (15 min call)

- Overall experience — is this helpful?
- What's the most valuable skill so far?
- Anything missing or unexpected?
- Any changes to schedule or preferences?
- Confirm: continue as-is or adjust

### Post-Week 1

- [ ] Update client record with any config changes made
- [ ] Move to standard monitoring cadence (weekly check-ins for month 1, then monthly)
- [ ] Note any feature requests or custom skill opportunities
- [ ] If existing client pilot: gather feedback for offer page testimonials

---

## Appendix A: Client Communication Templates

### Pre-Deployment Email (After Discovery Call)

```
Subject: Your AI Executive Assistant — Next Steps

Hi [Name],

Great chatting today! Here's what happens next:

1. **VPS Setup** — We need you to set up a small server for your agent.
   [Link to VPS setup instructions]
   Once it's ready, share the login details with us securely.

2. **Google Access** — We'll schedule a 10-minute call to connect your 
   Google Calendar and Gmail (you'll just click "Allow").

3. **[Slack/Discord] Setup** — We'll need workspace admin access to 
   install the agent bot. [Specific instructions based on channel]

Timeline: Once we have VPS access, we'll have your agent live within 
48 hours.

Questions? Reply here or ping me on Slack.

— [Atlas team member]
```

### Post-Handoff Email

```
Subject: Your AI EA is Live! 🎉

Hi [Name],

[Agent name] is up and running. Here's your quick reference:

📋 **What happens automatically:**
- Morning briefing at [time] every weekday
- End of day report at [time] Mon-Thu
- Inbox triage twice daily
- Meeting prep before your meetings
- Weekly review on Fridays

💬 **How to interact:**
- DM [agent name] on [Slack/Discord] anytime
- Ask about your calendar, tasks, inbox, or anything
- Say "add a task: [description]" to create tasks

📊 **Executive Dashboard:**
- [URL] (accessible via Tailscale)

📞 **Support:**
- Day 3 check-in: [date/time]
- Week 1 review: [date/time]
- Issues? Ping [contact] on Slack or email [email]

Welcome to the future of executive support!

— [Atlas team member]
```

---

## Appendix B: Decision Log

| # | Question | Decision | Rationale |
|---|----------|----------|-----------|
| 1 | Who runs the onboarding wizard? | Atlas Ops (Path 1) or Client (Path 2) | Path 1: client should never touch a terminal — we use intake data from discovery call. Path 2: client personalizes via wizard after deploy. |
| 2 | Who does VPS setup? | Atlas Ops (on client's VPS) | We SSH in, set up everything. Client just pays for the VPS. |
| 3 | Who does Google OAuth? | Atlas + Client together | We set up the project, client clicks "Allow" on a screen share. |
| 4 | Who creates the Slack app? | Atlas Ops | Need workspace admin — client grants temporary admin or does it together on a call. |
| 5 | Who pays for the VPS? | Client | Their infrastructure, their data. Clean liability boundary. |
| 6 | Who handles API keys? | TBD per client | Atlas-managed (bundled) vs client's own key — pricing model dependent. |
| 7 | Does the EA interact with the agent? | Yes — trained during handoff | EA gets a DM channel with the agent for coordination. |
| 8 | Three deployment paths vs one? | Three paths defined (Full-Service, Hybrid, DIY) | Full-Service (Path 1) is the current standard. Hybrid (Path 2) enables faster deployment for existing EA clients who prefer to personalize their own agent. DIY (Path 3) is documented but not offered — ready for when self-serve becomes a product tier. The key architectural decision: Path 2 defers context extraction until after infrastructure is live, using the agent's onboarding wizard instead of a discovery call. This reduces pre-deployment overhead and lets clients experience the agent early. |

---

## Appendix C: Role Assignments

| Role | Default Person | Backup | Responsibilities |
|------|---------------|--------|-----------------|
| Sales / Discovery | Edward | Colin | Run discovery call, collect intake, send next-steps email |
| Deployment / Ops | Silas | Colin | VPS setup, agent install, integrations, smoke test |
| Client Success / Handoff | Cesar | Colin | Handoff call, training, Week 1 monitoring, ongoing relationship |
| Technical Escalation | Colin | — | Complex bugs, architecture decisions, feature requests |

---

*This playbook is our deployment standard. Every client gets the same process.
Update this doc as we learn from each deployment.*
