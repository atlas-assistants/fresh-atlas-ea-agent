import { NextResponse } from "next/server";
import { getWorkspacePath } from "@/lib/db";
import fs from "fs";
import path from "path";

interface FileEntry {
  name: string;
  path: string;
  type: "file" | "directory";
  size: number;
  modified: string;
}

function listDir(dirPath: string, relativeTo: string): FileEntry[] {
  if (!fs.existsSync(dirPath)) return [];
  const entries = fs.readdirSync(dirPath, { withFileTypes: true });
  return entries
    .filter((e) => !e.name.startsWith("."))
    .map((e) => {
      const fullPath = path.join(dirPath, e.name);
      const relPath = path.relative(relativeTo, fullPath);
      const stat = fs.statSync(fullPath);
      return {
        name: e.name,
        path: relPath,
        type: e.isDirectory() ? "directory" as const : "file" as const,
        size: stat.size,
        modified: stat.mtime.toISOString(),
      };
    })
    .sort((a, b) => {
      if (a.type !== b.type) return a.type === "directory" ? -1 : 1;
      return a.name.localeCompare(b.name);
    });
}

export function GET() {
  const workspace = getWorkspacePath();
  const brainDir = path.join(workspace, "second-brain");

  // Second brain files
  const brainFiles = listDir(brainDir, workspace);

  // Core workspace files (read-only reference)
  const coreFiles = ["SOUL.md", "USER.md", "EA.md", "COMPANY.md", "AGENTS.md", "SECURITY.md", "WORKFLOWS.md", "ESCALATION.md", "HEARTBEAT.md", "MEMORY.md"]
    .filter((f) => fs.existsSync(path.join(workspace, f)))
    .map((f) => {
      const fullPath = path.join(workspace, f);
      const stat = fs.statSync(fullPath);
      return {
        name: f,
        path: f,
        type: "file" as const,
        size: stat.size,
        modified: stat.mtime.toISOString(),
      };
    });

  return NextResponse.json({ brainFiles, coreFiles });
}
