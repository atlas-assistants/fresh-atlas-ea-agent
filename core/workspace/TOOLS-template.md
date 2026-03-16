# TOOLS

## Available Integrations
- Google Calendar — read via scripts/google-api.sh calendar
- Gmail — read-only via scripts/google-api.sh gmail
- Fathom — meeting transcripts, polled by meeting-debrief skill
- Zapier MCP — email labeling, triggered by inbox-triage

## Notes
- All Google API calls use OAuth2 with auto-refresh
- Gmail is read-only — use Zapier for labeling actions
- Fathom transcripts arrive async — check for new ones, don't assume immediate availability
- Integrations may vary per deployment — check what's actually configured before using
