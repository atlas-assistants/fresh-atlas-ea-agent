#!/usr/bin/env bash
# init-databases.sh — Initialize all SQLite databases from schemas
# Idempotent — safe to run multiple times

set -euo pipefail

WORKSPACE="${OPENCLAW_WORKSPACE:-$HOME/.openclaw/workspace}"
DB_DIR="$WORKSPACE/db"
SCHEMA_DIR="$(dirname "$0")/schemas"

mkdir -p "$DB_DIR"

for schema in "$SCHEMA_DIR"/*.sql; do
    db_name=$(basename "$schema" .sql)
    db_path="$DB_DIR/${db_name}.db"
    
    if [ ! -f "$db_path" ] || [ ! -s "$db_path" ]; then
        sqlite3 "$db_path" < "$schema"
        echo "✓ Created $db_name.db"
    else
        echo "· $db_name.db already exists, skipping"
    fi
done

echo ""
echo "All databases ready at $DB_DIR"
