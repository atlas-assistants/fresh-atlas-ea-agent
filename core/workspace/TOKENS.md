# Template Tokens Reference

> All `[PLACEHOLDER]` tokens used across workspace, brain, and skill templates. The onboarding wizard collects these values and `deploy/generate-config.sh` replaces them during setup.

## Token Scope

| Scope | Scan Path | Phase |
|-------|-----------|-------|
| **Workspace root** | `workspace/*.md` | Phase 1 |
| **Brain knowledge** | `workspace/brain/knowledge/*.md` | Phase 1 |
| **Brain index & projects** | `workspace/brain/*.md`, `workspace/brain/projects/*.md` | Phase 1 |
| **Dashboard source** | `workspace/executive-dashboard/src/` | Phase 1b |
| **Skills** | `workspace/skills/*/SKILL.md` | Phase 1c |

## Executive Profile
| Token | Description | Used In | Example |
|-------|-------------|---------|---------|
| `[EXECUTIVE_NAME]` | Full name | workspace, brain, dashboard | John Smith |
| `[EXECUTIVE_FIRST_NAME]` | Preferred first name / nickname | workspace, brain, skills | John |
| `[EXECUTIVE_ROLE]` | Title/role | workspace, brain | CEO |
| `[EXECUTIVE_LOCATION]` | City, Country | workspace | New York, USA |
| `[EXECUTIVE_TIMEZONE]` | Timezone code | workspace | MST (UTC-7) |
| `[EXECUTIVE_CHANNEL_ID]` | Channel user ID | workspace | U0XXXXXXXXXX |

## Company
| Token | Description | Used In | Example |
|-------|-------------|---------|---------|
| `[COMPANY_NAME]` | Company name | workspace, brain, skills | Atlas Assistants |
| `[COMPANY_DESCRIPTION]` | One-line description | brain/knowledge | EA staffing + hybrid AI services |
| `[COMPANY_BRIEF_DESCRIPTION]` | Short for MEMORY.md | workspace | EA staffing → hybrid EA+AI pivot |
| `[COMPANY_WEBSITE]` | URL | brain/knowledge | atlasassistants.com |
| `[COMPANY_MISSION]` | Mission statement | brain/knowledge | Help leaders operate in their zone of genius |

## Agent
| Token | Description | Used In | Example |
|-------|-------------|---------|---------|
| `[AGENT_NAME]` | Agent's chosen name | workspace, brain, skills, dashboard | Max |
| `[AGENT_EMOJI]` | Agent emoji | workspace (IDENTITY.md) | :robot: |

## EA (Optional — only if EA role is enabled)
| Token | Description | Used In | Example |
|-------|-------------|---------|---------|
| `[EA_NAME]` | EA full name | workspace, brain, dashboard | Jane Smith |
| `[EA_FIRST_NAME]` | EA first name | workspace, brain, skills | Jane |
| `[EA_CHANNEL_ID]` | EA Channel user ID | workspace, brain | U0XXXXXXXXXX |
| `[EA_TIMEZONE]` | EA timezone | workspace, brain | EST (UTC-5) |

## Atlas Support
| Token | Description | Used In | Example |
|-------|-------------|---------|---------|
| `<!-- ATLAS_SUPPORT_CONTACTS -->` | Block marker — replaced with rendered contact list | brain/knowledge/atlas.md | (dynamic) |
| `<!-- ATLAS_SUPPORT_ROWS -->` | Block marker — replaced with user directory table rows | AGENTS.md | (dynamic) |

**Intake format (new):** `ATLAS_SUPPORT_CONTACTS` array of `{ name, channel_id, role }` objects.
**Intake format (legacy):** `ATLAS_SUPPORT_NAME` + `ATLAS_SUPPORT_CHANNEL_ID` — auto-converted to single-element array.

## Goals & Projects
| Token | Description | Used In | Example |
|-------|-------------|---------|---------|
| `[GOAL_1_TITLE]` | First major goal | brain/knowledge | Validate hybrid EA + AI offer |
| `[GOAL_1_DESCRIPTION]` | Goal details | brain/knowledge | Design and pilot AI-integrated service model |
| `[PROJECT_1]` | First key project | brain/knowledge | AI Executive Assistant build |
| `[CHALLENGE_1]` | First challenge | brain/knowledge | Client churn increasing |

## Infrastructure
| Token | Description | Used In | Example |
|-------|-------------|---------|---------|
| `[VPS_DETAILS]` | VPS connection info | workspace | Tailscale IP 100.x.x.x |
| `[PRIMARY_CHANNEL]` | Main messaging channel (slack/telegram/whatsapp/discord) | workspace, skills | slack |
| `[EXECUTIVE_CONTACT]` | Executive's DM target on chosen channel | workspace | @john or user ID |
| `[GROUP_DM_CHANNEL_ID]` | Group chat ID (executive + EA + agent) | workspace, skills | C0XXXXXXXXXX |
| `[GROUP_CHAT_SESSION_KEY]` | OpenClaw session key for group chat (computed by generate-config.sh) | workspace | agent:main:slack:group:c0xxxxxxxxxx |

## Values (brain/knowledge/company.md)
| Token | Description | Used In | Example |
|-------|-------------|---------|---------|
| `[VALUE_1_NAME]` | First company value name | brain/knowledge | 100% Responsibility |
| `[VALUE_1_DESCRIPTION]` | Value description | brain/knowledge | Own outcomes completely |

## Skill-Only Tokens (Phase 1c)
| Token | Description | Example |
|-------|-------------|---------|
| `[CLIENT_TZ_ABBREV]` | Client timezone abbreviation | MST |
| `[CLIENT_TIMEZONE]` | IANA timezone identifier | America/Denver |
| `[WORKSPACE_ROOT]` | Container workspace path (always `/home/node/.openclaw/workspace`) | /home/node/.openclaw/workspace |

## Permission Tiers (AGENTS.md)
| Token | Description | Example |
|-------|-------------|---------|
| `[EXECUTIVE_PERMISSION_TIER]` | Executive permission level | T1 |
| `[EA_PERMISSION_TIER]` | EA permission level | T2 |

---

*Used by: `deploy/generate-config.sh` during onboarding*
*Knowledge templates moved from `workspace/second-brain/` to `workspace/brain/knowledge/` in v2.*
