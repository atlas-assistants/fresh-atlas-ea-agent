"use client";

import { useEffect, useState, useCallback } from "react";
import { Button } from "@/components/ui/button";
import { Card, CardContent } from "@/components/ui/card";
import { MarkdownViewer, MarkdownEditor } from "@/components/markdown-viewer";
import { Input } from "@/components/ui/input";
import { Badge } from "@/components/ui/badge";
import { Separator } from "@/components/ui/separator";
import {
  Dialog,
  DialogContent,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";

interface FileEntry {
  name: string;
  path: string;
  type: "file" | "directory";
  size: number;
  modified: string;
}

function formatSize(bytes: number): string {
  if (bytes < 1024) return `${bytes}B`;
  return `${(bytes / 1024).toFixed(1)}KB`;
}

export default function BrainPage() {
  const [brainFiles, setBrainFiles] = useState<FileEntry[]>([]);
  const [coreFiles, setCoreFiles] = useState<FileEntry[]>([]);
  const [selectedPath, setSelectedPath] = useState<string | null>(null);
  const [content, setContent] = useState("");
  const [editContent, setEditContent] = useState("");
  const [editing, setEditing] = useState(false);
  const [saving, setSaving] = useState(false);
  const [createOpen, setCreateOpen] = useState(false);
  const [newFileName, setNewFileName] = useState("");
  const [isEditable, setIsEditable] = useState(false);

  const fetchFiles = useCallback(() => {
    fetch("/api/brain").then((r) => r.json()).then((data) => {
      setBrainFiles(data.brainFiles);
      setCoreFiles(data.coreFiles);
    });
  }, []);

  useEffect(() => { fetchFiles(); }, [fetchFiles]);

  const openFile = async (filePath: string) => {
    const res = await fetch(`/api/brain/file?path=${encodeURIComponent(filePath)}`);
    const data = await res.json();
    setContent(data.content);
    setEditContent(data.content);
    setSelectedPath(filePath);
    setIsEditable(filePath.startsWith("second-brain/") || (!filePath.includes("/") && filePath.endsWith(".md")));
    setEditing(false);
  };

  const saveFile = async () => {
    if (!selectedPath) return;
    setSaving(true);
    await fetch("/api/brain/file", {
      method: "PUT",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ path: selectedPath, content: editContent }),
    });
    setContent(editContent);
    setEditing(false);
    setSaving(false);
    fetchFiles();
  };

  const createFile = async () => {
    if (!newFileName.trim()) return;
    const fileName = newFileName.trim().endsWith(".md") ? newFileName.trim() : `${newFileName.trim()}.md`;
    const filePath = `second-brain/${fileName}`;
    await fetch("/api/brain/file", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ path: filePath, content: "" }),
    });
    setCreateOpen(false);
    setNewFileName("");
    fetchFiles();
    openFile(filePath);
  };

  return (
    <div className="flex gap-6 h-[calc(100vh-3rem)]">
      {/* File List */}
      <div className="w-64 flex flex-col min-h-0">
        <div className="flex items-center justify-between mb-4">
          <h1 className="text-2xl font-bold">Second Brain</h1>
        </div>

        <div className="flex-1 overflow-auto space-y-4">
          {/* Second Brain Files */}
          <div>
            <div className="flex items-center justify-between mb-2">
              <span className="text-xs font-semibold text-zinc-500 uppercase tracking-wider">Knowledge Base</span>
              <Button variant="ghost" size="sm" className="h-6 px-2 text-xs" onClick={() => setCreateOpen(true)}>
                + New
              </Button>
            </div>
            <div className="space-y-0.5">
              {brainFiles.map((file) => (
                <button
                  key={file.path}
                  onClick={() => openFile(file.path)}
                  className={`w-full text-left px-3 py-2 rounded-md text-sm transition-colors flex items-center justify-between ${
                    selectedPath === file.path
                      ? "bg-zinc-800 text-zinc-100"
                      : "text-zinc-400 hover:text-zinc-100 hover:bg-zinc-800/50"
                  }`}
                >
                  <span className="truncate">🧠 {file.name.replace(".md", "")}</span>
                  <span className="text-[10px] text-zinc-600 shrink-0 ml-2">{formatSize(file.size)}</span>
                </button>
              ))}
              {brainFiles.length === 0 && (
                <p className="text-xs text-zinc-600 px-3 py-2">No files yet</p>
              )}
            </div>
          </div>

          <Separator className="bg-zinc-800" />

          {/* Core Files (read-only) */}
          <div>
            <span className="text-xs font-semibold text-zinc-500 uppercase tracking-wider px-1">Workspace Files</span>
            <div className="space-y-0.5 mt-2">
              {coreFiles.map((file) => (
                <button
                  key={file.path}
                  onClick={() => openFile(file.path)}
                  className={`w-full text-left px-3 py-2 rounded-md text-sm transition-colors flex items-center justify-between ${
                    selectedPath === file.path
                      ? "bg-zinc-800 text-zinc-100"
                      : "text-zinc-400 hover:text-zinc-100 hover:bg-zinc-800/50"
                  }`}
                >
                  <span className="truncate">📄 {file.name}</span>
                  <span className="text-[10px] text-zinc-600 shrink-0 ml-2">{formatSize(file.size)}</span>
                </button>
              ))}
            </div>
          </div>
        </div>
      </div>

      {/* Content Viewer / Editor */}
      <div className="flex-1 flex flex-col min-h-0">
        {selectedPath ? (
          <>
            <div className="flex items-center justify-between mb-4">
              <div className="flex items-center gap-3">
                <h2 className="text-lg font-semibold">{selectedPath.split("/").pop()}</h2>
                {isEditable ? (
                  <Badge variant="outline" className="text-[10px] text-green-400 border-green-500/30">editable</Badge>
                ) : (
                  <Badge variant="outline" className="text-[10px] text-zinc-500 border-zinc-700">read-only</Badge>
                )}
              </div>
              {isEditable && (
                <div className="flex gap-2">
                  {editing ? (
                    <>
                      <Button onClick={saveFile} disabled={saving} size="sm">
                        {saving ? "Saving..." : "Save"}
                      </Button>
                      <Button variant="outline" size="sm" onClick={() => { setEditing(false); setEditContent(content); }}>
                        Cancel
                      </Button>
                    </>
                  ) : (
                    <Button variant="outline" size="sm" onClick={() => setEditing(true)}>
                      Edit
                    </Button>
                  )}
                </div>
              )}
            </div>
            <Card className="flex-1 bg-zinc-900 border-zinc-800 overflow-auto">
              <CardContent className="p-6">
                {editing ? (
                  <MarkdownEditor content={editContent} onChange={setEditContent} />
                ) : (
                  <MarkdownViewer content={content} />
                )}
              </CardContent>
            </Card>
          </>
        ) : (
          <div className="flex-1 flex items-center justify-center text-zinc-600">
            <p>Select a file to view</p>
          </div>
        )}
      </div>

      {/* Create File Dialog */}
      <Dialog open={createOpen} onOpenChange={setCreateOpen}>
        <DialogContent className="bg-zinc-900 border-zinc-800 max-w-sm">
          <DialogHeader>
            <DialogTitle>New Knowledge File</DialogTitle>
          </DialogHeader>
          <div className="space-y-4">
            <Input
              value={newFileName}
              onChange={(e) => setNewFileName(e.target.value)}
              placeholder="file-name.md"
              className="bg-zinc-800 border-zinc-700"
              autoFocus
              onKeyDown={(e) => e.key === "Enter" && createFile()}
            />
            <Button onClick={createFile} disabled={!newFileName.trim()} className="w-full">
              Create
            </Button>
          </div>
        </DialogContent>
      </Dialog>
    </div>
  );
}
