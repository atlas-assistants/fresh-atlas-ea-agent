#!/bin/bash
# Google API helper — handles token refresh and API calls
# Usage: google-api.sh calendar|gmail [args]

SECRETS_DIR="$HOME/.openclaw/secrets"
CREDS_FILE="$SECRETS_DIR/google-credentials.json"
TOKENS_FILE="$SECRETS_DIR/google-tokens.json"

# Read credentials
CLIENT_ID=$(jq -r '.installed.client_id' "$CREDS_FILE")
CLIENT_SECRET=$(jq -r '.installed.client_secret' "$CREDS_FILE")
REFRESH_TOKEN=$(jq -r '.refresh_token' "$TOKENS_FILE")

# Refresh access token
refresh_token() {
  RESPONSE=$(curl -s -X POST https://oauth2.googleapis.com/token \
    -d "client_id=$CLIENT_ID" \
    -d "client_secret=$CLIENT_SECRET" \
    -d "refresh_token=$REFRESH_TOKEN" \
    -d "grant_type=refresh_token")
  
  NEW_TOKEN=$(echo "$RESPONSE" | jq -r '.access_token')
  if [ "$NEW_TOKEN" = "null" ] || [ -z "$NEW_TOKEN" ]; then
    echo "ERROR: Token refresh failed" >&2
    echo "$RESPONSE" >&2
    exit 1
  fi
  
  # Update stored tokens
  jq --arg token "$NEW_TOKEN" '.access_token = $token' "$TOKENS_FILE" > "$TOKENS_FILE.tmp" && mv "$TOKENS_FILE.tmp" "$TOKENS_FILE"
  chmod 600 "$TOKENS_FILE"
  echo "$NEW_TOKEN"
}

TOKEN=$(refresh_token)

case "$1" in
  calendar)
    # Get today's events
    TODAY=$(date -u +%Y-%m-%dT00:00:00Z)
    TOMORROW=$(date -u -d "+1 day" +%Y-%m-%dT00:00:00Z)
    curl -s "https://www.googleapis.com/calendar/v3/calendars/primary/events?timeMin=$TODAY&timeMax=$TOMORROW&singleEvents=true&orderBy=startTime" \
      -H "Authorization: Bearer $TOKEN"
    ;;
  calendar-today)
    # Get today's events in executive's timezone
    TODAY=$(TZ="${AGENT_TIMEZONE:-America/New_York}" date +%Y-%m-%d)
    START="${TODAY}T00:00:00-07:00"
    END="${TODAY}T23:59:59-07:00"
    START_ENC=$(python3 -c "import urllib.parse; print(urllib.parse.quote('$START'))")
    END_ENC=$(python3 -c "import urllib.parse; print(urllib.parse.quote('$END'))")
    curl -s "https://www.googleapis.com/calendar/v3/calendars/primary/events?timeMin=$START_ENC&timeMax=$END_ENC&singleEvents=true&orderBy=startTime&maxResults=50" \
      -H "Authorization: Bearer $TOKEN"
    ;;
  calendar-tomorrow)
    # Get tomorrow's events in executive's timezone
    TOMORROW=$(TZ="${AGENT_TIMEZONE:-America/New_York}" date -d "+1 day" +%Y-%m-%d)
    START="${TOMORROW}T00:00:00-07:00"
    END="${TOMORROW}T23:59:59-07:00"
    START_ENC=$(python3 -c "import urllib.parse; print(urllib.parse.quote('$START'))")
    END_ENC=$(python3 -c "import urllib.parse; print(urllib.parse.quote('$END'))")
    curl -s "https://www.googleapis.com/calendar/v3/calendars/primary/events?timeMin=$START_ENC&timeMax=$END_ENC&singleEvents=true&orderBy=startTime&maxResults=50" \
      -H "Authorization: Bearer $TOKEN"
    ;;
  calendar-range)
    # Get events for a date range: $2=start, $3=end
    START="${2:-$(date -u +%Y-%m-%dT00:00:00Z)}"
    END="${3:-$(date -u -d '+7 days' +%Y-%m-%dT00:00:00Z)}"
    START_ENC=$(python3 -c "import urllib.parse; print(urllib.parse.quote('$START'))")
    END_ENC=$(python3 -c "import urllib.parse; print(urllib.parse.quote('$END'))")
    curl -s "https://www.googleapis.com/calendar/v3/calendars/primary/events?timeMin=$START_ENC&timeMax=$END_ENC&singleEvents=true&orderBy=startTime&maxResults=100" \
      -H "Authorization: Bearer $TOKEN"
    ;;
  gmail)
    # Get messages by query: $2=query (default: unread), $3=max (default: 10)
    QUERY="${2:-is:unread}"
    MAX="${3:-10}"
    
    # Get message list
    MESSAGES=$(curl -s "https://www.googleapis.com/gmail/v1/users/me/messages?maxResults=$MAX&q=$(python3 -c "import urllib.parse; print(urllib.parse.quote('$QUERY'))")" \
      -H "Authorization: Bearer $TOKEN")
    
    # Get details for each message
    IDS=$(echo "$MESSAGES" | jq -r '.messages[]?.id // empty')
    
    if [ -z "$IDS" ]; then
      echo '{"messages": []}'
      exit 0
    fi
    
    echo '{"messages": ['
    FIRST=true
    for ID in $IDS; do
      if [ "$FIRST" = true ]; then FIRST=false; else echo ","; fi
      curl -s "https://www.googleapis.com/gmail/v1/users/me/messages/$ID?format=metadata&metadataHeaders=From&metadataHeaders=Subject&metadataHeaders=Date" \
        -H "Authorization: Bearer $TOKEN"
    done
    echo ']}'
    ;;
  gmail-unread)
    # Unread messages from today — formatted for EOD inbox check
    TODAY=$(TZ="${AGENT_TIMEZONE:-America/New_York}" date +%Y/%m/%d)
    QUERY="is:unread after:$TODAY"
    MAX="${2:-15}"
    
    MESSAGES=$(curl -s "https://www.googleapis.com/gmail/v1/users/me/messages?maxResults=$MAX&q=$(python3 -c "import urllib.parse; print(urllib.parse.quote('$QUERY'))")" \
      -H "Authorization: Bearer $TOKEN")
    
    IDS=$(echo "$MESSAGES" | jq -r '.messages[]?.id // empty')
    TOTAL=$(echo "$MESSAGES" | jq -r '.resultSizeEstimate // 0')
    
    if [ -z "$IDS" ]; then
      echo "{\"total\": 0, \"messages\": []}"
      exit 0
    fi
    
    echo "{\"total\": $TOTAL, \"messages\": ["
    FIRST=true
    for ID in $IDS; do
      if [ "$FIRST" = true ]; then FIRST=false; else echo ","; fi
      curl -s "https://www.googleapis.com/gmail/v1/users/me/messages/$ID?format=metadata&metadataHeaders=From&metadataHeaders=Subject&metadataHeaders=Date&metadataHeaders=To" \
        -H "Authorization: Bearer $TOKEN"
    done
    echo "]}"
    ;;
  gmail-needs-attention)
    # Starred or important + unread — for inbox flagging
    QUERY="${2:-is:starred OR (is:important is:unread)}"
    MAX="${3:-10}"
    
    MESSAGES=$(curl -s "https://www.googleapis.com/gmail/v1/users/me/messages?maxResults=$MAX&q=$(python3 -c "import urllib.parse; print(urllib.parse.quote('$QUERY'))")" \
      -H "Authorization: Bearer $TOKEN")
    
    IDS=$(echo "$MESSAGES" | jq -r '.messages[]?.id // empty')
    
    if [ -z "$IDS" ]; then
      echo '{"messages": []}'
      exit 0
    fi
    
    echo '{"messages": ['
    FIRST=true
    for ID in $IDS; do
      if [ "$FIRST" = true ]; then FIRST=false; else echo ","; fi
      curl -s "https://www.googleapis.com/gmail/v1/users/me/messages/$ID?format=metadata&metadataHeaders=From&metadataHeaders=Subject&metadataHeaders=Date" \
        -H "Authorization: Bearer $TOKEN"
    done
    echo "]}"
    ;;
  gmail-triage-scan)
    # Fetch emails for triage: last N hours (default 24), up to 40 results
    # Returns messageId, from, subject, snippet, labelIds, date
    HOURS="${2:-24}"
    MAX="${3:-40}"
    QUERY="newer_than:${HOURS}h"

    MESSAGES=$(curl -s "https://www.googleapis.com/gmail/v1/users/me/messages?maxResults=$MAX&q=$(python3 -c "import urllib.parse; print(urllib.parse.quote('$QUERY'))")" \
      -H "Authorization: Bearer $TOKEN")

    IDS=$(echo "$MESSAGES" | jq -r '.messages[]?.id // empty')
    TOTAL=$(echo "$MESSAGES" | jq -r '.resultSizeEstimate // 0')

    if [ -z "$IDS" ]; then
      echo "{\"total\": 0, \"messages\": []}"
      exit 0
    fi

    echo "{\"total\": $TOTAL, \"query\": \"$QUERY\", \"messages\": ["
    FIRST=true
    for ID in $IDS; do
      if [ "$FIRST" = true ]; then FIRST=false; else echo ","; fi
      curl -s "https://www.googleapis.com/gmail/v1/users/me/messages/$ID?format=metadata&metadataHeaders=From&metadataHeaders=Subject&metadataHeaders=Date&metadataHeaders=To" \
        -H "Authorization: Bearer $TOKEN"
    done
    echo "]}"
    ;;
  calendar-create)
    # Create a calendar event
    # Usage: google-api.sh calendar-create '<json_body>'
    # JSON body: {"summary":"...", "start":{"dateTime":"...", "timeZone":"$AGENT_TIMEZONE"}, "end":{"dateTime":"...", "timeZone":"$AGENT_TIMEZONE"}}
    refresh_token
    BODY="$2"
    curl -s "https://www.googleapis.com/calendar/v3/calendars/primary/events" \
      -H "Authorization: Bearer $TOKEN" \
      -H "Content-Type: application/json" \
      -d "$BODY"
    ;;
  *)
    echo "Usage: google-api.sh calendar|calendar-today|calendar-tomorrow|calendar-range|calendar-create|gmail|gmail-unread|gmail-needs-attention|gmail-triage-scan [args]"
    exit 1
    ;;
esac
