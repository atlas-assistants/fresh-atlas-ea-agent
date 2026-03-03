# Atlas EA Agent

**AI Executive Assistant — by Atlas Assistants**

A complete AI Executive Assistant that protects your executive's time, drives execution, and keeps nothing falling through the cracks. Built on [OpenClaw](https://openclaw.ai).

---

## What's Included

- **8 automated skills** — SOD/EOD reports, inbox triage, meeting prep & debrief, weekly review, security maintenance, second brain updates
- **Task management** — SQLite-backed task board with status workflow
- **Meeting intelligence** — auto-debrief from Fathom transcripts, people database
- **Memory system** — daily logs, long-term memory, learnings database
- **Executive Dashboard** — Next.js dashboard with goals, tasks, reports, calendar, alerts
- **Deploy scripts** — onboarding intake, config generation, dashboard setup

## Quick Start

```bash
# 1. Install (after OpenClaw is running)
bash deploy/install-a.sh

# 2. Onboard (agent-driven or manual)
bash deploy/generate-config.sh intake-values.json

# 3. Dashboard (optional)
bash deploy/setup-dashboard.sh
```

## Package Structure

```
atlas-ea-agent/
├── SKILL.md                    # Agent entry point + onboarding wizard
├── README.md                   # This file
├── VERSION.md                  # Version + changelog
├── core/
│   ├── workspace/              # Template files (SOUL, USER, COMPANY, etc.)
│   ├── skills/                 # 8 automated skills
│   ├── scripts/                # Helper scripts (google-api, fathom, tasks)
│   ├── cron/                   # Cron job manifest
│   └── second-brain/           # Second brain templates
├── db/
│   ├── sqlite/                 # SQLite schemas + init scripts
│   └── supabase/               # Supabase migrations (Version B, future)
├── deploy/
│   ├── install-a.sh            # Version A installer
│   ├── generate-config.sh      # Token replacement + config generation
│   ├── setup-dashboard.sh      # Executive Dashboard setup
│   ├── onboarding-intake.json  # Intake model definition
│   ├── RUNBOOK.md              # Deployment guide
│   └── SKILL-CATALOG.md        # Skill reference + integration matrix
├── mission-control/
│   └── local/                  # Executive Dashboard source (Next.js)
└── examples/
    ├── solo-ceo/               # Single exec, no human EA
    ├── ceo-plus-ea/            # Exec + human EA
    └── full-stack/             # All integrations enabled
```

## Agent Tier Model

| Tier | Agent | Personality | Use Case |
|------|-------|-------------|----------|
| **1 (This)** | AI Executive Assistant | Operational, task-focused, protective | Single exec + human EA |
| **2 (Future)** | AI Chief of Staff | Strategic partner, team orchestrator | Multi-agent teams |

## Docs

- [Deployment Runbook](deploy/RUNBOOK.md)
- [Skill Catalog](deploy/SKILL-CATALOG.md)
- [Onboarding Intake Model](deploy/onboarding-intake.json)
- [Token Reference](core/workspace/TOKENS.md)

---

*Built by Atlas Assistants · Powered by OpenClaw*
