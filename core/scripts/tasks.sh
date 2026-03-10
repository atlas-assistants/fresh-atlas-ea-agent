#!/usr/bin/env bash
# tasks.sh — Task management CLI for CoS Agent (SQLite version)
# Usage: tasks.sh <command> [options]

set -euo pipefail

# Database path — resolve relative to workspace
WORKSPACE="${OPENCLAW_WORKSPACE:-$HOME/.openclaw/workspace}"
DB="${TASKS_DB:-$WORKSPACE/db/tasks.db}"

# Initialize DB if needed
init_db() {
    if [ ! -f "$DB" ] || [ ! -s "$DB" ]; then
        local schema_dir="$(dirname "$0")/../schemas"
        if [ -f "$schema_dir/tasks.sql" ]; then
            sqlite3 "$DB" < "$schema_dir/tasks.sql"
            echo "✓ Tasks database initialized at $DB"
        else
            echo "ERROR: Schema file not found at $schema_dir/tasks.sql" >&2
            exit 1
        fi
    fi
}

# Commands
cmd_add() {
    local title="${1:?Usage: tasks.sh add <title> [--priority high] [--status backlog] [--project <id>] [--tags <tags>] [--notes <notes>]}"
    shift
    local priority="medium" status="backlog" project="" tags="" notes="" due=""
    
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --priority) priority="$2"; shift 2 ;;
            --status) status="$2"; shift 2 ;;
            --project) project="$2"; shift 2 ;;
            --tags) tags="$2"; shift 2 ;;
            --notes) notes="$2"; shift 2 ;;
            --due) due="$2"; shift 2 ;;
            *) shift ;;
        esac
    done

    local id=$(sqlite3 "$DB" "INSERT INTO tasks (title, priority, status, project_id, tags, notes, due_date) VALUES ('$(echo "$title" | sed "s/'/''/g")', '$priority', '$status', $([ -n "$project" ] && echo "$project" || echo "NULL"), $([ -n "$tags" ] && echo "'$tags'" || echo "NULL"), $([ -n "$notes" ] && echo "'$(echo "$notes" | sed "s/'/''/g")'" || echo "NULL"), $([ -n "$due" ] && echo "'$due'" || echo "NULL")) RETURNING id;")
    
    sqlite3 "$DB" "INSERT INTO activity_log (task_id, action, new_value, source) VALUES ($id, 'created', '$status', 'cli');"
    echo "✓ Task #$id created: $title [$priority/$status]"
}

cmd_list() {
    local status_filter="" priority_filter="" limit="50"
    
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --status) status_filter="$2"; shift 2 ;;
            --priority) priority_filter="$2"; shift 2 ;;
            --limit) limit="$2"; shift 2 ;;
            *) shift ;;
        esac
    done

    local where="WHERE 1=1"
    [ -n "$status_filter" ] && where="$where AND status IN ($(echo "$status_filter" | sed "s/[^,]*/'\0'/g"))"
    [ -n "$priority_filter" ] && where="$where AND priority = '$priority_filter'"

    sqlite3 -header -column "$DB" "SELECT id, title, status, priority, tags, date(updated_at) as updated FROM tasks $where AND status != 'archive' ORDER BY CASE priority WHEN 'critical' THEN 1 WHEN 'high' THEN 2 WHEN 'medium' THEN 3 WHEN 'low' THEN 4 END, updated_at DESC LIMIT $limit;"
}

cmd_update() {
    local id="${1:?Usage: tasks.sh update <id> [--status <status>] [--priority <priority>] [--notes <notes>] [--tags <tags>]}"
    shift

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --status)
                local old=$(sqlite3 "$DB" "SELECT status FROM tasks WHERE id=$id;")
                sqlite3 "$DB" "UPDATE tasks SET status='$2', updated_at=datetime('now') $([ "$2" = "done" ] && echo ", completed_at=datetime('now')") WHERE id=$id;"
                sqlite3 "$DB" "INSERT INTO activity_log (task_id, action, old_value, new_value, source) VALUES ($id, 'status_change', '$old', '$2', 'cli');"
                echo "✓ Task #$id: $old → $2"
                shift 2 ;;
            --priority)
                sqlite3 "$DB" "UPDATE tasks SET priority='$2', updated_at=datetime('now') WHERE id=$id;"
                echo "✓ Task #$id priority → $2"
                shift 2 ;;
            --notes)
                sqlite3 "$DB" "UPDATE tasks SET notes='$(echo "$2" | sed "s/'/''/g")', updated_at=datetime('now') WHERE id=$id;"
                echo "✓ Task #$id notes updated"
                shift 2 ;;
            --tags)
                sqlite3 "$DB" "UPDATE tasks SET tags='$2', updated_at=datetime('now') WHERE id=$id;"
                echo "✓ Task #$id tags → $2"
                shift 2 ;;
            *) shift ;;
        esac
    done
}

cmd_search() {
    local query="${1:?Usage: tasks.sh search <query>}"
    sqlite3 -header -column "$DB" "SELECT t.id, t.title, t.status, t.priority FROM tasks t JOIN tasks_fts f ON t.id = f.rowid WHERE tasks_fts MATCH '$(echo "$query" | sed "s/'/''/g")' AND t.status != 'archive' ORDER BY rank LIMIT 20;"
}

cmd_show() {
    local id="${1:?Usage: tasks.sh show <id>}"
    sqlite3 -header -column "$DB" "SELECT * FROM tasks WHERE id=$id;"
    echo ""
    echo "--- Checklist ---"
    local checklist=$(sqlite3 "$DB" "SELECT checklist FROM tasks WHERE id=$id;")
    if [ -n "$checklist" ] && [ "$checklist" != "null" ]; then
        echo "$checklist" | python3 -c "
import json, sys
items = json.load(sys.stdin)
for i, item in enumerate(items):
    mark = '✓' if item.get('done') else ' '
    print(f'  [{mark}] {i}: {item[\"text\"]}')
done = sum(1 for i in items if i.get('done'))
print(f'  Progress: {done}/{len(items)}')
" 2>/dev/null || echo "  (none)"
    else
        echo "  (none)"
    fi
    echo ""
    echo "--- Comments ---"
    sqlite3 -column "$DB" "SELECT author || ' (' || datetime(created_at, 'localtime') || '): ' || content FROM task_comments WHERE task_id=$id ORDER BY created_at;" 2>/dev/null || echo "  (none)"
    echo ""
    echo "--- Activity Log ---"
    sqlite3 -header -column "$DB" "SELECT action, details, actor, created_at FROM activity_log WHERE entity_type='task' AND entity_id=$id ORDER BY created_at;"
}

cmd_comment() {
    local id="${1:?Usage: tasks.sh comment <id> \"message\"}"
    local message="${2:?Usage: tasks.sh comment <id> \"message\"}"
    local author="${TASK_ACTOR:-CLI}"

    sqlite3 "$DB" "INSERT INTO task_comments (task_id, author, content) VALUES ($id, '$(echo "$author" | sed "s/'/''/g")', '$(echo "$message" | sed "s/'/''/g")');"

    local title=$(sqlite3 "$DB" "SELECT title FROM tasks WHERE id=$id;")
    sqlite3 "$DB" "INSERT INTO activity_log (entity_type, entity_id, action, details, actor) VALUES ('task', $id, 'commented', '$(echo "$title" | sed "s/'/''/g")', '$(echo "$author" | sed "s/'/''/g")');"

    echo "✓ Comment added to task #$id by $author"
}

cmd_checklist() {
    local id="${1:?Usage: tasks.sh checklist <id> add \"item\" | toggle <index>}"
    local action="${2:?Usage: tasks.sh checklist <id> add \"item\" | toggle <index>}"

    case "$action" in
        add)
            local item="${3:?Usage: tasks.sh checklist <id> add \"item\"}"
            local current=$(sqlite3 "$DB" "SELECT checklist FROM tasks WHERE id=$id;")
            if [ -z "$current" ] || [ "$current" = "null" ]; then
                current="[]"
            fi
            local updated=$(echo "$current" | python3 -c "
import json, sys
items = json.load(sys.stdin)
items.append({'text': sys.argv[1], 'done': False})
print(json.dumps(items))
" "$item")
            sqlite3 "$DB" "UPDATE tasks SET checklist='$(echo "$updated" | sed "s/'/''/g")' WHERE id=$id;"
            echo "✓ Added checklist item to task #$id"
            ;;
        toggle)
            local index="${3:?Usage: tasks.sh checklist <id> toggle <index>}"
            local current=$(sqlite3 "$DB" "SELECT checklist FROM tasks WHERE id=$id;")
            if [ -z "$current" ] || [ "$current" = "null" ]; then
                echo "ERROR: No checklist on task #$id" >&2
                exit 1
            fi
            local updated=$(echo "$current" | python3 -c "
import json, sys
items = json.load(sys.stdin)
idx = int(sys.argv[1])
if 0 <= idx < len(items):
    items[idx]['done'] = not items[idx]['done']
    print(json.dumps(items))
else:
    print('ERROR: Index out of range', file=sys.stderr)
    sys.exit(1)
" "$index")
            sqlite3 "$DB" "UPDATE tasks SET checklist='$(echo "$updated" | sed "s/'/''/g")' WHERE id=$id;"
            echo "✓ Toggled checklist item $index on task #$id"
            ;;
        *)
            echo "Usage: tasks.sh checklist <id> add \"item\" | toggle <index>" >&2
            exit 1
            ;;
    esac
}

cmd_sacred_six() {
    local week="${1:-$(date +%Y-W%V)}"
    sqlite3 -header -column "$DB" "SELECT id, title, status, priority FROM tasks WHERE tags LIKE '%sacred-six%' AND status NOT IN ('archive') ORDER BY CASE priority WHEN 'critical' THEN 1 WHEN 'high' THEN 2 WHEN 'medium' THEN 3 WHEN 'low' THEN 4 END;"
}

# Main
init_db

case "${1:-help}" in
    add) shift; cmd_add "$@" ;;
    list) shift; cmd_list "$@" ;;
    update) shift; cmd_update "$@" ;;
    search) shift; cmd_search "$@" ;;
    show) shift; cmd_show "$@" ;;
    comment) shift; cmd_comment "$@" ;;
    checklist) shift; cmd_checklist "$@" ;;
    sacred-six) shift; cmd_sacred_six "$@" ;;
    help|*)
        echo "tasks.sh — Task management CLI"
        echo ""
        echo "Commands:"
        echo "  add <title> [--priority high] [--status backlog] [--tags <tags>]"
        echo "  list [--status today,in_progress] [--priority high]"
        echo "  update <id> [--status done] [--priority high] [--notes <text>]"
        echo "  search <query>"
        echo "  show <id>"
        echo "  comment <id> \"message\""
        echo "  checklist <id> add \"item\" | toggle <index>"
        echo "  sacred-six [week]"
        ;;
esac
