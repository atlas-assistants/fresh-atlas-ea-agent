import { NextRequest, NextResponse } from "next/server";
import { getWorkspacePath } from "@/lib/db";
import fs from "fs";
import path from "path";

export function GET(req: NextRequest) {
  const workspace = getWorkspacePath();
  const filePath = req.nextUrl.searchParams.get("path");
  if (!filePath) return NextResponse.json({ error: "path required" }, { status: 400 });

  // Security: prevent path traversal
  const resolved = path.resolve(workspace, filePath);
  if (!resolved.startsWith(workspace)) {
    return NextResponse.json({ error: "Access denied" }, { status: 403 });
  }

  if (!fs.existsSync(resolved)) {
    return NextResponse.json({ error: "Not found" }, { status: 404 });
  }

  const content = fs.readFileSync(resolved, "utf-8");
  const stat = fs.statSync(resolved);

  return NextResponse.json({
    path: filePath,
    content,
    size: stat.size,
    modified: stat.mtime.toISOString(),
  });
}

export function PUT(req: NextRequest) {
  const workspace = getWorkspacePath();

  return req.json().then(({ path: filePath, content }) => {
    if (!filePath) return NextResponse.json({ error: "path required" }, { status: 400 });

    const resolved = path.resolve(workspace, filePath);
    if (!resolved.startsWith(workspace)) {
      return NextResponse.json({ error: "Access denied" }, { status: 403 });
    }

    // Allow editing second-brain files and workspace root .md files
    const isSecondBrain = filePath.startsWith("second-brain/");
    const isWorkspaceMd = !filePath.includes("/") && filePath.endsWith(".md");
    if (!isSecondBrain && !isWorkspaceMd) {
      return NextResponse.json({ error: "Only second-brain and workspace .md files are editable" }, { status: 403 });
    }

    const dir = path.dirname(resolved);
    if (!fs.existsSync(dir)) fs.mkdirSync(dir, { recursive: true });

    fs.writeFileSync(resolved, content, "utf-8");

    return NextResponse.json({ ok: true, path: filePath });
  });
}

export function POST(req: NextRequest) {
  const workspace = getWorkspacePath();

  return req.json().then(({ path: filePath, content }) => {
    if (!filePath) return NextResponse.json({ error: "path required" }, { status: 400 });

    const resolved = path.resolve(workspace, filePath);
    if (!resolved.startsWith(workspace) || !filePath.startsWith("second-brain/")) {
      return NextResponse.json({ error: "Can only create files in second-brain/" }, { status: 403 });
    }

    if (fs.existsSync(resolved)) {
      return NextResponse.json({ error: "File already exists" }, { status: 409 });
    }

    const dir = path.dirname(resolved);
    if (!fs.existsSync(dir)) fs.mkdirSync(dir, { recursive: true });

    fs.writeFileSync(resolved, content || `# ${path.basename(filePath, ".md")}\n`, "utf-8");

    return NextResponse.json({ ok: true, path: filePath }, { status: 201 });
  });
}
