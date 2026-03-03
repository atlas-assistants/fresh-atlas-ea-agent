import { NextRequest, NextResponse } from "next/server";
import { execSync } from "child_process";
import path from "path";

const WORKSPACE = process.env.WORKSPACE_PATH || process.env.HOME + "/.openclaw/workspace";
const SCRIPT = path.join(WORKSPACE, "scripts/google-api.sh");

function getWeekBounds(offsetWeeks = 0) {
  const now = new Date();
  const day = now.getDay(); // 0=Sun
  const monday = new Date(now);
  monday.setDate(now.getDate() - (day === 0 ? 6 : day - 1) + offsetWeeks * 7);
  monday.setHours(0, 0, 0, 0);
  const sunday = new Date(monday);
  sunday.setDate(monday.getDate() + 7);
  return { start: monday.toISOString(), end: sunday.toISOString() };
}

export function GET(req: NextRequest) {
  const offset = parseInt(req.nextUrl.searchParams.get("week") || "0");
  const { start, end } = getWeekBounds(offset);

  try {
    // Temporarily set env for the script
    const result = execSync(
      `bash ${SCRIPT} calendar-range "${start}" "${end}"`,
      { env: { ...process.env, HOME: process.env.HOME || "/root" }, timeout: 10000 }
    ).toString();

    const data = JSON.parse(result);
    const events = (data.items || []).map((e: Record<string, unknown>) => ({
      id: e.id,
      title: e.summary,
      start: (e.start as Record<string, string>)?.dateTime || (e.start as Record<string, string>)?.date,
      end: (e.end as Record<string, string>)?.dateTime || (e.end as Record<string, string>)?.date,
      allDay: !(e.start as Record<string, string>)?.dateTime,
      attendees: ((e.attendees as Record<string, string>[]) || []).map((a) => a.email),
      location: e.location,
      description: e.description,
      color: e.colorId,
    }));

    return NextResponse.json({ events, weekStart: start, weekEnd: end });
  } catch (err) {
    return NextResponse.json({ error: String(err), events: [], weekStart: start, weekEnd: end });
  }
}
