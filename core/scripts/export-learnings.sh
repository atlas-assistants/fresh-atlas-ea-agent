#!/bin/bash
# Export learnings.db to markdown for memory_search indexing
# Output: memory/learnings-export.md

set -euo pipefail

WORKSPACE="$(cd "$(dirname "$0")/.." && pwd)"
DB="$WORKSPACE/db/learnings.db"
OUTPUT="$WORKSPACE/memory/learnings-export.md"

if [ ! -f "$DB" ]; then
    echo "No learnings.db found at $DB"
    exit 0
fi

COUNT=$(sqlite3 "$DB" "SELECT COUNT(*) FROM learnings;" 2>/dev/null || echo "0")
if [ "$COUNT" = "0" ]; then
    echo "No learnings to export"
    exit 0
fi

DB_PATH="$DB" OUT_PATH="$OUTPUT" python3 -c "
import sqlite3, os

conn = sqlite3.connect(os.environ['DB_PATH'])
cur = conn.cursor()

with open(os.environ['OUT_PATH'], 'w') as f:
    f.write('# Learnings Database Export\n\n')
    f.write('> Auto-generated from db/learnings.db. Do not edit directly.\n\n')

    for category in ['technical', 'decision', 'context', 'preference', 'pattern']:
        cur.execute('SELECT title, content, source, date(created_at) FROM learnings WHERE category=? ORDER BY created_at DESC', (category,))
        rows = cur.fetchall()
        if not rows:
            continue

        f.write(f'## {category.title()}\n\n')
        for title, content, source, date in rows:
            f.write(f'### {title}\n')
            f.write(f'{content}\n')
            if source:
                f.write(f'*Source: {source} | {date}*\n')
            else:
                f.write(f'*Added: {date}*\n')
            f.write('\n')
        f.write('---\n\n')

conn.close()
"

echo "Exported $COUNT learnings to $OUTPUT"
