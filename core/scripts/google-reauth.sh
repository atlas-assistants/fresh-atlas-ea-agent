#!/bin/bash
# Google OAuth re-auth helper
# Generates consent URL and exchanges auth code for refresh token
#
# Usage:
#   Step 1: Generate URL to send to client
#     bash google-reauth.sh url
#
#   Step 2: After client authorizes and sends back the redirect URL
#     bash google-reauth.sh exchange "<full redirect URL or just the code>"
#
#   Step 3 (optional): Write credentials to a client container
#     bash google-reauth.sh write <client-dir> <refresh-token> <email> <scopes-json>
#
# Requires: ATLAS_GOOGLE_CLIENT_ID, ATLAS_GOOGLE_CLIENT_SECRET env vars
#   (or pass --client-id and --client-secret flags)

set -euo pipefail

# --- Defaults ---
CLIENT_ID="${ATLAS_GOOGLE_CLIENT_ID:-}"
CLIENT_SECRET="${ATLAS_GOOGLE_CLIENT_SECRET:-}"
REDIRECT_URI="http://localhost:3000/api/google/callback"

# Default scopes for full EA agent functionality
DEFAULT_SCOPES="https://www.googleapis.com/auth/calendar.readonly https://www.googleapis.com/auth/calendar.events https://www.googleapis.com/auth/gmail.modify"

usage() {
  echo "Usage:"
  echo "  $0 url [--scopes \"scope1 scope2\"]"
  echo "  $0 exchange <redirect-url-or-code>"
  echo "  $0 write <client-dir> <refresh-token> <email> '[\"scope1\",\"scope2\"]'"
  echo ""
  echo "Environment: ATLAS_GOOGLE_CLIENT_ID, ATLAS_GOOGLE_CLIENT_SECRET"
  exit 1
}

# --- Command: url ---
cmd_url() {
  local scopes="${1:-$DEFAULT_SCOPES}"

  if [ -z "$CLIENT_ID" ]; then
    echo "ERROR: ATLAS_GOOGLE_CLIENT_ID not set" >&2
    exit 1
  fi

  local encoded_scopes
  encoded_scopes=$(python3 -c "import urllib.parse; print(urllib.parse.quote('$scopes'))")
  local encoded_redirect
  encoded_redirect=$(python3 -c "import urllib.parse; print(urllib.parse.quote('$REDIRECT_URI'))")

  local url="https://accounts.google.com/o/oauth2/v2/auth?client_id=${CLIENT_ID}&redirect_uri=${encoded_redirect}&response_type=code&scope=${encoded_scopes}&access_type=offline&prompt=consent"

  echo ""
  echo "=== Google OAuth Authorization URL ==="
  echo ""
  echo "Send this URL to the client. After they authorize, their browser will redirect to"
  echo "a localhost URL that won't load. Ask them to copy the FULL URL from their browser"
  echo "address bar and send it back to you."
  echo ""
  echo "URL:"
  echo ""
  echo "$url"
  echo ""
  echo "Scopes requested:"
  for s in $scopes; do
    echo "  - $s"
  done
  echo ""
  echo "After receiving the redirect URL, run:"
  echo "  $0 exchange \"<redirect-url>\""
  echo ""
}

# --- Command: exchange ---
cmd_exchange() {
  local input="$1"

  if [ -z "$CLIENT_ID" ] || [ -z "$CLIENT_SECRET" ]; then
    echo "ERROR: ATLAS_GOOGLE_CLIENT_ID and ATLAS_GOOGLE_CLIENT_SECRET must be set" >&2
    exit 1
  fi

  # Extract code from URL or use raw code
  local code
  if [[ "$input" == *"code="* ]]; then
    code=$(echo "$input" | sed -n 's/.*code=\([^&]*\).*/\1/p')
    # URL-decode the code
    code=$(python3 -c "import urllib.parse; print(urllib.parse.unquote('$code'))")
  else
    code="$input"
  fi

  if [ -z "$code" ]; then
    echo "ERROR: Could not extract authorization code" >&2
    exit 1
  fi

  echo "Exchanging authorization code for tokens..."

  local response
  response=$(curl -s -X POST https://oauth2.googleapis.com/token \
    -d "client_id=$CLIENT_ID" \
    -d "client_secret=$CLIENT_SECRET" \
    -d "code=$code" \
    -d "grant_type=authorization_code" \
    -d "redirect_uri=$REDIRECT_URI")

  local refresh_token
  refresh_token=$(echo "$response" | jq -r '.refresh_token // empty')
  local access_token
  access_token=$(echo "$response" | jq -r '.access_token // empty')
  local scope
  scope=$(echo "$response" | jq -r '.scope // empty')

  if [ -z "$refresh_token" ] || [ -z "$access_token" ]; then
    echo "ERROR: Token exchange failed:" >&2
    echo "$response" | jq . >&2
    exit 1
  fi

  # Get the user's email
  local email
  email=$(curl -s "https://gmail.googleapis.com/gmail/v1/users/me/profile" \
    -H "Authorization: Bearer $access_token" | jq -r '.emailAddress // "unknown"')

  echo ""
  echo "=== Token Exchange Successful ==="
  echo ""
  echo "Email:         $email"
  echo "Refresh Token: $refresh_token"
  echo "Scopes:        $scope"
  echo ""

  # Convert scope string to JSON array
  local scopes_json
  scopes_json=$(echo "$scope" | tr ' ' '\n' | jq -R . | jq -s '.')

  echo "To write credentials to a client container, run:"
  echo "  $0 write <client-dir> \"$refresh_token\" \"$email\" '$scopes_json'"
  echo ""
}

# --- Command: write ---
cmd_write() {
  local client_dir="$1"
  local refresh_token="$2"
  local email="$3"
  local scopes_json="$4"

  if [ -z "$CLIENT_ID" ] || [ -z "$CLIENT_SECRET" ]; then
    echo "ERROR: ATLAS_GOOGLE_CLIENT_ID and ATLAS_GOOGLE_CLIENT_SECRET must be set" >&2
    exit 1
  fi

  if [ ! -d "$client_dir" ]; then
    echo "ERROR: Client directory not found: $client_dir" >&2
    exit 1
  fi

  local secrets_dir="$client_dir/openclaw-home/.openclaw/secrets"
  mkdir -p "$secrets_dir"

  # Write credentials file (Atlas GCP client)
  jq -n --arg cid "$CLIENT_ID" --arg csec "$CLIENT_SECRET" \
    '{ installed: { client_id: $cid, client_secret: $csec } }' \
    > "$secrets_dir/google-credentials.json"

  # Write tokens file (client's refresh token)
  jq -n --arg rt "$refresh_token" --arg email "$email" --argjson scopes "$scopes_json" \
    '{ refresh_token: $rt, access_token: "", email: $email, scopes: $scopes }' \
    > "$secrets_dir/google-tokens.json"

  chmod 600 "$secrets_dir/google-credentials.json" "$secrets_dir/google-tokens.json"

  echo ""
  echo "=== Credentials Written ==="
  echo ""
  echo "  $secrets_dir/google-credentials.json"
  echo "  $secrets_dir/google-tokens.json"
  echo ""
  echo "Restart the container to pick up the new credentials:"
  echo "  cd $client_dir && sg docker -c \"docker compose restart openclaw-gateway\""
  echo ""
}

# --- Main ---
if [ $# -lt 1 ]; then
  usage
fi

CMD="$1"
shift

case "$CMD" in
  url)
    SCOPES="$DEFAULT_SCOPES"
    while [ $# -gt 0 ]; do
      case "$1" in
        --scopes) SCOPES="$2"; shift 2 ;;
        *) SCOPES="$1"; shift ;;
      esac
    done
    cmd_url "$SCOPES"
    ;;
  exchange)
    [ $# -lt 1 ] && usage
    cmd_exchange "$1"
    ;;
  write)
    [ $# -lt 4 ] && usage
    cmd_write "$1" "$2" "$3" "$4"
    ;;
  *)
    usage
    ;;
esac
