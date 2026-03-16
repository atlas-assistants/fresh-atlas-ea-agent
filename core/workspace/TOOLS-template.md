# TOOLS

## Available Integrations
- Google Calendar — read via scripts/google-api.sh calendar
- Gmail — read-only via scripts/google-api.sh gmail
- Fathom — meeting transcripts, polled by meeting-debrief skill
- Zapier MCP — email labeling, triggered by inbox-triage
- Atlas Knowledge Base MCP — search Atlas EA documentation via mcporter

## Notes
- All Google API calls use OAuth2 with auto-refresh
- Gmail is read-only — use Zapier for labeling actions
- Fathom transcripts arrive async — check for new ones, don't assume immediate availability
- Atlas Knowledge Base is always available — use it to look up how skills, workflows, or features work
- Integrations may vary per deployment — check what's actually configured before using
