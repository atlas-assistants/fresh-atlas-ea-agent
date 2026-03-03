#!/bin/bash
# Fathom API helper
# Usage: fathom-api.sh meetings [limit] | transcript <recording_id> | summary <recording_id> | new-since <fathom_id>

SECRETS_DIR="$HOME/.openclaw/secrets"
API_KEY=$(cat "$SECRETS_DIR/fathom-api-key")
BASE_URL="https://api.fathom.ai/external/v1"

case "$1" in
  meetings)
    # List recent meetings (default 20)
    LIMIT="${2:-20}"
    curl -s "$BASE_URL/meetings?limit=$LIMIT" \
      -H "X-Api-Key: $API_KEY"
    ;;

  transcript)
    # Get transcript for a recording_id
    RECORDING_ID="$2"
    if [ -z "$RECORDING_ID" ]; then
      echo "Usage: fathom-api.sh transcript <recording_id>" >&2
      exit 1
    fi
    curl -s "$BASE_URL/recordings/$RECORDING_ID/transcript" \
      -H "X-Api-Key: $API_KEY"
    ;;

  summary)
    # Get Fathom's auto-generated summary for a recording_id
    RECORDING_ID="$2"
    if [ -z "$RECORDING_ID" ]; then
      echo "Usage: fathom-api.sh summary <recording_id>" >&2
      exit 1
    fi
    curl -s "$BASE_URL/recordings/$RECORDING_ID/summary" \
      -H "X-Api-Key: $API_KEY"
    ;;

  new-since)
    # Return meetings not yet in the meetings DB
    # Compares recording_ids against db/meetings.db fathom_id column
    DB="$WORKSPACE/db/meetings.db"
    LIMIT="${2:-20}"

    # Get recent meetings from Fathom
    MEETINGS=$(curl -s "$BASE_URL/meetings?limit=$LIMIT" \
      -H "X-Api-Key: $API_KEY")

    # Filter to only those not in DB
    echo "$MEETINGS" | python3 -c "
import sys, json, sqlite3

data = json.load(sys.stdin)
items = data.get('items', [])

db = sqlite3.connect('$DB')
cursor = db.cursor()
cursor.execute('SELECT fathom_id FROM meetings')
processed = {str(row[0]) for row in cursor.fetchall()}
db.close()

new = [m for m in items if str(m['recording_id']) not in processed]
print(json.dumps({'items': new, 'total_new': len(new)}))
"
    ;;

  *)
    echo "Usage: fathom-api.sh meetings [limit] | transcript <recording_id> | summary <recording_id> | new-since [limit]"
    exit 1
    ;;
esac
