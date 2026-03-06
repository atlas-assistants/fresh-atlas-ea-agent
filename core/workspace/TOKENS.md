# Template Tokens Reference

> All `[PLACEHOLDER]` tokens used across workspace templates. The onboarding wizard collects these values and replaces them during setup.

## Executive Profile
| Token | Description | Example |
|-------|-------------|---------|
| `[EXECUTIVE_NAME]` | Full name | John Smith |
| `[EXECUTIVE_FIRST_NAME]` | Preferred first name / nickname | John |
| `[EXECUTIVE_ROLE]` | Title/role | CEO |
| `[EXECUTIVE_LOCATION]` | City, Country | New York, USA |
| `[EXECUTIVE_TIMEZONE]` | Timezone code | MST (UTC-7) |
| `[EXECUTIVE_CHANNEL_ID]` | Channel user ID | U0XXXXXXXXXX |

## Company
| Token | Description | Example |
|-------|-------------|---------|
| `[COMPANY_NAME]` | Company name | Atlas Assistants |
| `[COMPANY_DESCRIPTION]` | One-line description | EA staffing + hybrid AI services |
| `[COMPANY_BRIEF_DESCRIPTION]` | Short for MEMORY.md | EA staffing → hybrid EA+AI pivot |
| `[COMPANY_WEBSITE]` | URL | atlasassistants.com |
| `[COMPANY_MISSION]` | Mission statement | Help leaders operate in their zone of genius |

## Agent
| Token | Description | Example |
|-------|-------------|---------|
| `[AGENT_NAME]` | Agent's chosen name | Max |

## EA (Optional — only if EA role is enabled)
| Token | Description | Example |
|-------|-------------|---------|
| `[EA_NAME]` | EA full name | Jane Smith |
| `[EA_FIRST_NAME]` | EA first name | Jane |
| `[EA_CHANNEL_ID]` | EA Channel user ID | U0XXXXXXXXXX |
| `[EA_TIMEZONE]` | EA timezone | EST (UTC-5) |

## Atlas Support
| Token | Description | Example |
|-------|-------------|---------|
| `[ATLAS_SUPPORT_NAME]` | Atlas support contact name | Colin Pal |
| `[ATLAS_SUPPORT_CHANNEL_ID]` | Atlas support Channel user ID | U0XXXXXXXXXX |

## Goals & Projects
| Token | Description | Example |
|-------|-------------|---------|
| `[GOAL_1_TITLE]` | First major goal | Validate hybrid EA + AI offer |
| `[GOAL_1_DESCRIPTION]` | Goal details | Design and pilot AI-integrated service model |
| `[PROJECT_1]` | First key project | AI Chief of Staff build |
| `[CHALLENGE_1]` | First challenge | Client churn increasing |

## Infrastructure
| Token | Description | Example |
|-------|-------------|---------|
| `[VPS_DETAILS]` | VPS connection info | Tailscale IP 100.x.x.x |
| `[PRIMARY_CHANNEL]` | Main messaging channel (slack/telegram/whatsapp/discord) | slack |
| `[EXECUTIVE_CONTACT]` | Executive's DM target on chosen channel | @john or user ID |
| `[GROUP_DM_CHANNEL_ID]` | Group chat ID (executive + EA + agent) | C0XXXXXXXXXX |
| `[GROUP_CHAT_SESSION_KEY]` | OpenClaw session key for group chat (computed by generate-config.sh) | agent:main:slack:group:c0xxxxxxxxxx |

## Values (COMPANY.md)
| Token | Description | Example |
|-------|-------------|---------|
| `[VALUE_1_NAME]` | First company value name | 100% Responsibility |
| `[VALUE_1_DESCRIPTION]` | Value description | Own outcomes completely |

---

*Used by: `deploy/generate-config.sh` during onboarding*
