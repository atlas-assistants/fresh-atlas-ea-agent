import { NextResponse } from "next/server";
import { getWorkspacePath } from "@/lib/db";
import fs from "fs";
import path from "path";

interface MemoryFile {
  name: string;
  date: string;
  path: string;
  size: number;
  modified: string;
}

export function GET() {
  const workspace = getWorkspacePath();
  const memoryDir = path.join(workspace, "memory");

  // Daily logs
  const dailyLogs: MemoryFile[] = [];
  if (fs.existsSync(memoryDir)) {
    const files = fs.readdirSync(memoryDir).filter((f) => f.endsWith(".md")).sort().reverse();
    for (const file of files) {
      const fullPath = path.join(memoryDir, file);
      const stat = fs.statSync(fullPath);
      dailyLogs.push({
        name: file,
        date: file.replace(".md", ""),
        path: `memory/${file}`,
        size: stat.size,
        modified: stat.mtime.toISOString(),
      });
    }
  }

  // MEMORY.md
  const memoryMdPath = path.join(workspace, "MEMORY.md");
  let memoryMd = null;
  if (fs.existsSync(memoryMdPath)) {
    const stat = fs.statSync(memoryMdPath);
    memoryMd = {
      path: "MEMORY.md",
      size: stat.size,
      modified: stat.mtime.toISOString(),
      sizeLimit: 4096,
      percentUsed: Math.round((stat.size / 4096) * 100),
    };
  }

  return NextResponse.json({ dailyLogs, memoryMd });
}
