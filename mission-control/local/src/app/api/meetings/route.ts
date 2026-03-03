import { NextRequest, NextResponse } from "next/server";
import { getMeetingsDb } from "@/lib/meetings-db";

export function GET(req: NextRequest) {
  const db = getMeetingsDb();
  const url = req.nextUrl;
  const type = url.searchParams.get("type");
  const person = url.searchParams.get("person");
  const search = url.searchParams.get("search");
  const limit = parseInt(url.searchParams.get("limit") || "50");
  const offset = parseInt(url.searchParams.get("offset") || "0");

  // If search query, use FTS5
  if (search) {
    try {
      const rows = db
        .prepare(
          `SELECT m.* FROM meetings m
           JOIN meetings_fts f ON m.id = f.rowid
           WHERE meetings_fts MATCH ?
           ORDER BY m.date DESC
           LIMIT ? OFFSET ?`
        )
        .all(search, limit, offset);
      return NextResponse.json({ meetings: rows });
    } catch {
      // FTS match error — fall through to regular query
    }
  }

  // Build filtered query
  const conditions: string[] = [];
  const params: unknown[] = [];

  if (type) {
    conditions.push("m.type = ?");
    params.push(type);
  }
  if (person) {
    conditions.push("m.attendees LIKE ?");
    params.push(`%${person}%`);
  }

  const where = conditions.length > 0 ? "WHERE " + conditions.join(" AND ") : "";

  const rows = db
    .prepare(
      `SELECT m.id, m.fathom_id, m.title, m.date, m.attendees, m.type, m.tags,
              m.summary, m.decisions, m.share_url, m.created_at
       FROM meetings m ${where}
       ORDER BY m.date DESC
       LIMIT ? OFFSET ?`
    )
    .all(...params, limit, offset);

  // Get distinct types and attendee names for filter dropdowns
  const types = db
    .prepare("SELECT DISTINCT type FROM meetings WHERE type IS NOT NULL ORDER BY type")
    .all()
    .map((r) => (r as Record<string, unknown>).type);

  // Extract unique attendee names from JSON arrays
  const attendeeRows = db
    .prepare("SELECT DISTINCT attendees FROM meetings WHERE attendees IS NOT NULL")
    .all() as { attendees: string }[];

  const attendeeSet = new Set<string>();
  for (const row of attendeeRows) {
    try {
      const names = JSON.parse(row.attendees);
      if (Array.isArray(names)) names.forEach((n: string) => attendeeSet.add(n));
    } catch {
      // attendees might be comma-separated string
      row.attendees.split(",").forEach((n: string) => {
        const trimmed = n.trim();
        if (trimmed) attendeeSet.add(trimmed);
      });
    }
  }

  return NextResponse.json({
    meetings: rows,
    filters: {
      types,
      attendees: Array.from(attendeeSet).sort(),
    },
  });
}
