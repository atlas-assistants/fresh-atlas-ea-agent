---
name: atlas-ea-agent
version: 1.1.0-alpha
description: "AI Executive Assistant agent by Atlas Assistants. Full operational system: 8 automated skills (SOD/EOD reports, inbox triage, meeting prep/debrief, weekly review), task management, meeting intelligence, memory system, security hardening, and executive dashboard. Protects exec time, drives execution, keeps nothing falling through the cracks."
tags: [executive-assistant, ea, operations, productivity, enterprise, production]
author: Atlas Assistants
metadata: {"openclaw":{"emoji":"🎯","requires":{"bins":["bash","sed","find","sqlite3","jq","curl"],"optionalBins":["openclaw"],"env":[],"optionalEnv":["ANTHROPIC_API_KEY"]},"stateDirs":["~/workspace","~/workspace/memory","~/workspace/db","~/workspace/skills","~/workspace/scripts","~/workspace/reports","~/workspace/second-brain","~/workspace/projects"],"persistence":"Creates workspace files, SQLite databases, skills, and scripts under ~/workspace/. Requires Google OAuth for calendar/email skills. Optional: Fathom API for meeting transcripts."}}
---

# 🎯 Atlas AI Executive Assistant

**A complete AI Executive Assistant — operational skills, memory, task management, meeting intelligence, and executive dashboard. Protects your time, drives execution, keeps nothing falling through the cracks.**

---

## Deployment

This agent is deployed by Atlas Assistants using a structured pipeline:

1. **Client fills out intake form** → generates `intake-values.json`
2. **Atlas Ops runs `install-a.sh`** → installs template workspace files, skills, scripts, databases
3. **Atlas Ops runs `generate-config.sh intake-values.json`** → replaces template tokens with client data, generates cron config and dashboard state
4. **Integrations configured** → Google OAuth (gmail.modify for labels), channel adapter, optional Fathom
5. **Cron jobs registered** → `register-crons.sh` runs automatically inside the container
6. **Smoke test + handoff** → validate everything works, train client + EA

See `deploy/DEPLOYMENT-PLAYBOOK.md` for the full playbook.

---

## Operating Mode

Once deployed, the agent operates according to SOUL.md (Executive Assistant identity), AGENTS.md (operating rules), and the activated skills run on their cron schedules.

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
- `memory/{decisions,patterns,corrections}.md` — Topic-based working memory
- `memory/people/` — One file per person

### EA Integration
If the executive has an EA, `EA.md` is generated from the template during config. The EA gets collaborative access with guardrails (see EA-template.md and AGENTS-template.md multi-user roles).

### Channel Support
The agent works with any OpenClaw-supported channel adapter:
- **Slack** — recommended, full feature support
- **Telegram** — simpler setup, bot token only
- **WhatsApp** — Business API required
- **Discord** — free, good for technical clients

Channel is configured during deployment via `PRIMARY_CHANNEL` in the intake form.

---

## What's Included

| Component | Files | Purpose |
|-----------|-------|---------|
| Workspace Templates | 13 .md files | Identity, rules, memory, security, team, escalation |
| Skills | 8 operational skills | Automated daily/weekly workflows |
| Database Schemas | 4 SQLite schemas | Tasks, meetings, people, learnings |
| Helper Scripts | 3 bash scripts | Google API, Fathom API, learnings |
| Task CLI | tasks.sh | Full CRUD task management |
| Skill Metadata | skills/*/skill.json | Per-skill schedule, delivery, session config |
| Deploy Scripts | install-a.sh, generate-config.sh | Installer + config generator |
| Second Brain | 3 templates | Goals, team, task protocol |
| Executive Dashboard | executive-dashboard/local/ | Next.js dashboard (tasks, meetings, reports, KPIs) |

---

## License

Proprietary — Atlas Assistants. Not for redistribution.
