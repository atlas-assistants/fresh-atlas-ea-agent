#!/usr/bin/env bash
# Learnings DB helper — search, add, list
DB="$(dirname "$0")/../db/learnings.db"

case "${1:-help}" in
  add)
    # Usage: learnings.sh add <category> <title> <content> [source]
    sqlite3 "$DB" "INSERT INTO learnings (category, title, content, source) VALUES ('$2', '$(echo "$3" | sed "s/'/''/g")', '$(echo "$4" | sed "s/'/''/g")', '$(echo "${5:-}" | sed "s/'/''/g")');"
    echo "✅ Added learning: $3"
    ;;
  search)
    # Usage: learnings.sh search <query>
    sqlite3 -header -column "$DB" "SELECT id, category, title, substr(content,1,80) as content_preview, created_at FROM learnings_fts WHERE learnings_fts MATCH '\"$(echo "$2" | sed "s/'/''/g")\"' ORDER BY rank LIMIT 10;"
    ;;
  list)
    # Usage: learnings.sh list [category]
    if [ -n "$2" ]; then
      sqlite3 -header -column "$DB" "SELECT id, category, title, substr(content,1,60) as preview, created_at FROM learnings WHERE category='$2' ORDER BY created_at DESC LIMIT 20;"
    else
      sqlite3 -header -column "$DB" "SELECT id, category, title, substr(content,1,60) as preview, created_at FROM learnings ORDER BY created_at DESC LIMIT 20;"
    fi
    ;;
  count)
    sqlite3 "$DB" "SELECT category, count(*) as cnt FROM learnings GROUP BY category ORDER BY cnt DESC;"
    ;;
  *)
    echo "Usage: learnings.sh {add|search|list|count}"
    echo "  add <category> <title> <content> [source]"
    echo "  search <query>"
    echo "  list [category]"
    echo "  count"
    echo "Categories: preference, decision, pattern, technical, relationship, context"
    ;;
esac
