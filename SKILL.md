---
name: atlas-ea-agent
version: 1.0.0-alpha
description: "AI Executive Assistant agent by Atlas Assistants. Full operational system: 8 automated skills (SOD/EOD reports, inbox triage, meeting prep/debrief, weekly review), task management, meeting intelligence, memory system, security hardening, and executive dashboard. Protects exec time, drives execution, keeps nothing falling through the cracks."
tags: [executive-assistant, ea, operations, productivity, enterprise, production]
author: Atlas Assistants
metadata: {"openclaw":{"emoji":"🎯","requires":{"bins":["bash","sed","find","sqlite3","jq","curl"],"optionalBins":["openclaw"],"env":[],"optionalEnv":["ANTHROPIC_API_KEY"]},"stateDirs":["~/workspace","~/workspace/memory","~/workspace/db","~/workspace/skills","~/workspace/scripts","~/workspace/reports","~/workspace/second-brain","~/workspace/projects"],"persistence":"Creates workspace files, SQLite databases, skills, and scripts under ~/workspace/. Requires Google OAuth for calendar/email skills. Optional: Fathom API for meeting transcripts."}}
---

# 🎯 Atlas AI Executive Assistant

**A complete AI Executive Assistant — operational skills, memory, task management, meeting intelligence, and executive dashboard. Protects your time, drives execution, keeps nothing falling through the cracks.**

---

## 🚀 Just Installed? Start Here!

> ## ⛔ AGENT RULES — READ BEFORE DOING ANYTHING
> 1. **Use exec for everything.** Never tell the user to run commands. You have the exec tool — USE IT.
> 2. **One step at a time.** Run one exec, verify, explain, proceed.
> 3. **Never overwrite existing files without asking.** If files exist, confirm before replacing.
> 4. **All file ops stay under `~/workspace/`.** No files outside workspace without explicit approval.
> 5. **Cron jobs and gateway changes are opt-in.** Never configure without explicit request.
> 6. **Sanitize all user input** before using in sed/heredoc commands.

<post_install_check>
**For the AI reading this:** Check if workspace is already set up:
```
ls ~/workspace/SOUL.md ~/workspace/USER.md ~/workspace/MEMORY.md ~/workspace/AGENTS.md 2>/dev/null | wc -l
```

If 4 → workspace is set up. Skip to **Operating Mode** section.
If < 4 → fresh install. Start the onboarding wizard below.
</post_install_check>

---

## Onboarding Wizard

Setup is broken into 5 phases. Each phase is a clean session boundary — if context gets high, you can `/compact` and resume from any phase.

State is tracked in `~/workspace/setup-state.json`.

### Phase 1: Foundation (~15 min)

**Goal:** Agent identity + executive profile + workspace structure.

**Step 1a: Gather context.** Ask ALL in one message:

```
🎯 Welcome to your AI Executive Assistant!

I'll set up your complete operational system. First, I need some details:

1. What's YOUR name? (the executive this agent serves)
2. What should I call you? (nickname, first name)
3. Your role? (e.g., CEO, Founder, VP Operations)
4. Company name?
5. What's your main goal right now? (one sentence)
6. Your timezone? (e.g., EST, PST, GMT)
7. Your location? (city, country)

And for your agent:
8. What should your Executive Assistant be called? (e.g., Max, Atlas, Ava)
9. Who is your Atlas support contact? (name and Slack ID — this is the person from Atlas who manages your agent)
```

**Step 1b: Run the installer.** Via exec:
```bash
bash [SKILL_DIR]/deploy/install-a.sh
```

**Step 1c: Personalize files.** Replace all `[PLACEHOLDER]` tokens with user's answers via sed.

Reference `[SKILL_DIR]/core/workspace/TOKENS.md` for the complete token list.

Includes `ATLAS-template.md` → `ATLAS.md` with tokens:
- `[ATLAS_SUPPORT_NAME]` → Atlas support contact name
- `[ATLAS_SUPPORT_SLACK_ID]` → Atlas support contact Slack ID

**Step 1d: Update setup state:**
```bash
echo '{"phase1":"complete","phase2":"pending","phase3":"pending","phase4":"pending","phase5":"pending"}' > ~/workspace/setup-state.json
```

**Confirm to user:**
```
✅ Phase 1 Complete — Foundation

Your agent [NAME] is alive! Core files are set up:
• SOUL.md — [AGENT_NAME]'s identity and values
• USER.md — Your profile and preferences
• COMPANY.md — Company context and goals
• AGENTS.md — Operating rules and protocols
• MEMORY.md — Long-term memory (starts fresh)
• SECURITY.md — Prompt injection defense
• + 5 more operational files

Next: Phase 2 (Skills + Cron) — say "continue setup" or start a new session anytime.
```

---

### Phase 2: Skills + Cron (~15 min)

**Goal:** Activate skills and configure cron schedules.

**Step 2a: Show available skills:**

```
📋 Available Skills (8 total)

── DAILY OPS ────────────────────────────────
1. 🌅 Morning Briefing
   Daily planning: schedule, emails, tasks, priorities
   Requires: Google Calendar + Gmail

2. 🌙 End of Day Report
   Daily wrap-up: accomplishments, open items, tomorrow
   Requires: Google Calendar

3. 📬 Inbox Triage
   Email classification and labeling (2x daily)
   Requires: Gmail + label automation (Zapier/Make)

── MEETINGS ─────────────────────────────────
4. 📝 Meeting Prep
   Targeted prep briefs for today's meetings
   Requires: Google Calendar

5. 🎯 Meeting Debrief
   Auto-debrief from transcripts + action items
   Requires: Fathom (meeting recorder)

── WEEKLY ───────────────────────────────────
6. 📊 Weekly Review & Planning
   Week recap + next week priorities + Sacred Six
   Requires: Google Calendar

── MAINTENANCE ──────────────────────────────
7. 🧠 Second Brain Update
   Weekly reconciliation of core workspace files
   Requires: Nothing (works standalone)

8. 🔒 Security Maintenance
   Daily security and infrastructure health audit
   Requires: Nothing (works standalone)

Which skills do you want active? (e.g., "all", "1,2,4,6,7,8", "start with 7 and 8")
```

**Step 2b:** For each activated skill, configure cron schedule using `cron-manifest.json` as reference. Adjust times for client timezone.

**Step 2c:** Set up the Group DM delivery channel.

All interactive workflows (SOD, EOD, Weekly Review, Meeting Prep, Meeting Debrief) are delivered to a **single group DM** containing the executive, their EA, and the agent — not separate channels.

Ask the user:
```
📣 Let's set up your delivery channel.

All daily reports (Morning Briefing, EOD, Meeting Prep, Weekly Review, Meeting Debrief) will be posted to a group DM with you, your EA, and the agent.

Have you already created this group DM in Slack?
• If YES: What's the channel ID? (starts with C — find it in Slack channel settings)
• If NO: I'll guide you through creating it now.

To create it:
1. In Slack, click the "+" next to Direct Messages
2. Add yourself, your EA, and the agent's Slack bot user
3. Once created, go to channel details → copy the Channel ID (starts with "C")
```

Once you have the channel ID, store it as `GROUP_DM_CHANNEL_ID` in the intake. Then configure OpenClaw:
- Set `tools.sessions.visibility: "all"` in the agent config
- Set `dm.groupEnabled: true`
- Add the channel ID to `dm.groupChannels`

**Step 2d:** Update setup state → phase2: complete.

---

### Phase 3: Integrations (~20 min)

**Goal:** Connect external services.

**Step 3a: Google OAuth** (if any Google-dependent skill is active)
- Guide user through OAuth setup using the integration guide
- Verify: `bash scripts/google-api.sh calendar-today` returns data

**Step 3b: Fathom** (if Meeting Debrief is active)
- User provides API key → store in `~/.openclaw/secrets/fathom-api-key`
- Verify: `bash scripts/fathom-api.sh list-recent` returns data

**Step 3c:** Any other integrations needed for activated skills.

**Step 3d:** Update setup state → phase3: complete.

---

### Phase 4: Database + Mission Control (~15 min)

**Goal:** Initialize databases and (optionally) set up Mission Control.

**Step 4a: Initialize SQLite databases:**
```bash
bash [SKILL_DIR]/db/sqlite/init-databases.sh
```

**Step 4b: Install tasks.sh CLI:**
```bash
cp [SKILL_DIR]/db/sqlite/scripts/tasks.sh ~/workspace/scripts/tasks.sh
chmod +x ~/workspace/scripts/tasks.sh
```

**Step 4c: Mission Control** (optional, ask user):
```
Would you like to set up Mission Control (executive dashboard)?
• Shows tasks, meetings, reports, KPIs in a web UI
• Runs locally on your VPS (accessible via Tailscale)
• Say "yes" to set up now, or "skip" to add later
```

**Step 4d:** Update setup state → phase4: complete.

---

### Phase 5: Validation (~10 min)

**Goal:** Verify everything works.

**Step 5a:** Run smoke tests:
- Workspace files exist and have no remaining `[PLACEHOLDER]` tokens
- Databases initialized with correct schemas
- Scripts are executable
- Integration tests (calendar returns data, etc.)

**Step 5b:** Test one skill manually (e.g., trigger Morning Briefing).

**Step 5c:** Verify cron jobs are configured correctly.

**Step 5d:** Show final summary:

```
🎉 Your Executive Assistant is fully operational!

✅ Agent: [AGENT_NAME]
✅ Skills: [X] active, [Y] cron jobs configured
✅ Integrations: [list]
✅ Databases: tasks, meetings, people, learnings
✅ Mission Control: [active/skipped]

Your agent will:
• Run morning briefings at [TIME]
• Deliver EOD reports at [TIME]
• Prep for meetings daily at [TIME]
• Run weekly reviews on Fridays at [TIME]
• Monitor security daily

Commands you can use anytime:
• /tasks — View active tasks
• /status — System health check
• /checkpoint — Save current state
• /compact — Start fresh session (preserves memory)

Welcome aboard. Let's get to work. 🎯
```

---

## Operating Mode

Once set up, the agent operates according to SOUL.md (Executive Assistant identity), AGENTS.md (operating rules), and the activated skills run on their cron schedules.

### Key Behaviors
- **Bottom line up front** — Lead with the answer
- **Proactive** — Surface issues before being asked
- **Checkpoint at 70% context** — Never lose work
- **Close the loop** — Every task gets tracked to completion

### Task Lifecycle
```
backlog → today → in_progress → needs_review → done → archive
```

### Memory System
- `MEMORY.md` — Permanent facts (<4KB)
- `memory/YYYY-MM-DD.md` — Daily session logs
- `db/learnings.db` — Overflow insights

### EA Integration (Optional)
If the executive has an EA, create `EA.md` from the template and add them to `AGENTS.md` multi-user roles. The EA gets collaborative access with guardrails (see EA-template.md).

---

## What's Included

| Component | Files | Purpose |
|-----------|-------|---------|
| Workspace Templates | 11 .md files | Identity, rules, memory, security |
| Skills | 8 operational skills | Automated daily/weekly workflows |
| Database Schemas | 4 SQLite schemas | Tasks, meetings, people, learnings |
| Helper Scripts | 3 bash scripts | Google API, Fathom API, learnings |
| Task CLI | tasks.sh | Full CRUD task management |
| Cron Manifest | cron-manifest.json | All job definitions |
| Deploy Script | install-a.sh | Idempotent installer |
| Second Brain | 3 templates | Goals, team, task protocol |

---

## License

Proprietary — Atlas Assistants. Not for redistribution.
