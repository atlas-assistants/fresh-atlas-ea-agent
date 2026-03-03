import { NextRequest, NextResponse } from "next/server";
import { getDb } from "@/lib/db";

export function GET(_req: NextRequest, { params }: { params: Promise<{ id: string }> }) {
  return params.then(({ id }) => {
    const db = getDb();
    const task = db.prepare(`
      SELECT t.*, 
             COALESCE(p.name, '') as project_name,
             (SELECT GROUP_CONCAT(tags.name, ',') FROM task_tags JOIN tags ON tags.id=tag_id WHERE task_id=t.id) as tags
      FROM tasks t
      LEFT JOIN projects p ON t.project_id = p.id
      WHERE t.id = ?
    `).get(id);

    if (!task) return NextResponse.json({ error: "Not found" }, { status: 404 });
    return NextResponse.json(task);
  });
}

export function PATCH(req: NextRequest, { params }: { params: Promise<{ id: string }> }) {
  return Promise.all([req.json(), params]).then(([body, { id }]) => {
    const db = getDb();
    const fields = ["title", "description", "project_id", "priority", "status", "owner", "due_date", "blocked_by", "blocked_reason", "notes", "completed_at"];

    for (const field of fields) {
      if (body[field] !== undefined) {
        db.prepare(`UPDATE tasks SET ${field} = ? WHERE id = ?`).run(body[field], id);
      }
    }

    if (body.tags && Array.isArray(body.tags)) {
      db.prepare("DELETE FROM task_tags WHERE task_id = ?").run(id);
      for (const tag of body.tags) {
        db.prepare("INSERT OR IGNORE INTO tags (name) VALUES (?)").run(tag.trim());
        db.prepare("INSERT OR IGNORE INTO task_tags (task_id, tag_id) VALUES (?, (SELECT id FROM tags WHERE name=?))").run(id, tag.trim());
      }
    }

    const updated = db.prepare(`
      SELECT t.*, COALESCE(p.name, '') as project_name,
             (SELECT GROUP_CONCAT(tags.name, ',') FROM task_tags JOIN tags ON tags.id=tag_id WHERE task_id=t.id) as tags
      FROM tasks t LEFT JOIN projects p ON t.project_id = p.id WHERE t.id = ?
    `).get(id);

    return NextResponse.json(updated);
  });
}

export function DELETE(_req: NextRequest, { params }: { params: Promise<{ id: string }> }) {
  return params.then(({ id }) => {
    const db = getDb();
    db.prepare("DELETE FROM tasks WHERE id = ?").run(id);
    return NextResponse.json({ ok: true });
  });
}
