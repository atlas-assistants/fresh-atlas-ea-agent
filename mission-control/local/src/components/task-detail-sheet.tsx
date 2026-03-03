"use client";

import { useState, useEffect } from "react";
import { Sheet, SheetContent, SheetHeader, SheetTitle } from "@/components/ui/sheet";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { Separator } from "@/components/ui/separator";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";

interface Task {
  id: number;
  title: string;
  description: string | null;
  project_id: number | null;
  priority: string;
  status: string;
  owner: string;
  due_date: string | null;
  blocked_by: number | null;
  blocked_reason: string | null;
  notes: string | null;
  created_at: string;
  updated_at: string;
  completed_at: string | null;
  project_name: string;
  tags: string | null;
}

interface Project {
  id: number;
  name: string;
}

interface Props {
  task: Task | null;
  onClose: () => void;
  onUpdated: () => void;
  projects?: Project[];
}

const statusConfig: Record<string, { label: string; color: string; bg: string }> = {
  backlog: { label: "Backlog", color: "text-[rgba(240,238,255,0.5)]", bg: "bg-[rgba(251,254,247,0.05)] border-[rgba(251,254,247,0.1)]" },
  today: { label: "Today", color: "text-[#F5C542]", bg: "bg-[rgba(245,197,66,0.1)] border-[rgba(245,197,66,0.25)]" },
  in_progress: { label: "In Progress", color: "text-[#5C70FF]", bg: "bg-[rgba(92,112,255,0.1)] border-[rgba(92,112,255,0.25)]" },
  blocked: { label: "Blocked", color: "text-[#ff4466]", bg: "bg-[rgba(255,68,102,0.1)] border-[rgba(255,68,102,0.25)]" },
  needs_review: { label: "Needs Review", color: "text-[#07BEB8]", bg: "bg-[rgba(7,190,184,0.1)] border-[rgba(7,190,184,0.2)]" },
  done: { label: "Done", color: "text-[#B675F5]", bg: "bg-[rgba(182,117,245,0.1)] border-[rgba(182,117,245,0.25)]" },
  archive: { label: "Archive", color: "text-[rgba(240,238,255,0.2)]", bg: "bg-[rgba(251,254,247,0.03)] border-[rgba(251,254,247,0.05)]" },
};

const priorityConfig: Record<string, { color: string; bg: string }> = {
  high: { color: "text-[#ff6680]", bg: "bg-[rgba(255,68,102,0.1)] border-[rgba(255,68,102,0.25)]" },
  med: { color: "text-[#B675F5]", bg: "bg-[rgba(182,117,245,0.1)] border-[rgba(182,117,245,0.25)]" },
  low: { color: "text-[#5C70FF]", bg: "bg-[rgba(92,112,255,0.1)] border-[rgba(92,112,255,0.25)]" },
};

function formatDate(dateStr: string): string {
  const d = new Date(dateStr + (dateStr.includes("T") ? "" : "T00:00:00Z"));
  return d.toLocaleDateString("en-US", { month: "short", day: "numeric", year: "numeric" });
}

function timeAgo(dateStr: string): string {
  const now = new Date();
  const date = new Date(dateStr + "Z");
  const diff = Math.floor((now.getTime() - date.getTime()) / 1000);
  if (diff < 60) return "just now";
  if (diff < 3600) return `${Math.floor(diff / 60)}m ago`;
  if (diff < 86400) return `${Math.floor(diff / 3600)}h ago`;
  return `${Math.floor(diff / 86400)}d ago`;
}

export function TaskDetailSheet({ task, onClose, onUpdated, projects = [] }: Props) {
  const [editing, setEditing] = useState(false);
  const [title, setTitle] = useState("");
  const [description, setDescription] = useState("");
  const [notes, setNotes] = useState("");
  const [status, setStatus] = useState("");
  const [priority, setPriority] = useState("");
  const [owner, setOwner] = useState("");
  const [dueDate, setDueDate] = useState("");
  const [projectId, setProjectId] = useState<string>("none");
  const [sacredSix, setSacredSix] = useState(false);

  useEffect(() => {
    if (task) {
      setTitle(task.title);
      setDescription(task.description || "");
      setNotes(task.notes || "");
      setStatus(task.status);
      setPriority(task.priority);
      setOwner(task.owner);
      setDueDate(task.due_date || "");
      setProjectId(task.project_id ? String(task.project_id) : "none");
      setSacredSix(task.tags?.split(",").includes("sacred-six") || false);
      setEditing(false);
    }
  }, [task]);

  const handleSave = async () => {
    if (!task) return;
    const wasSacredSix = task.tags?.split(",").includes("sacred-six") || false;
    const currentTags = task.tags ? task.tags.split(",").filter(t => t !== "sacred-six") : [];
    if (sacredSix) currentTags.push("sacred-six");

    await fetch(`/api/tasks/${task.id}`, {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        title, description: description || null, notes: notes || null,
        status, priority, owner, due_date: dueDate || null,
        project_id: projectId && projectId !== "none" ? parseInt(projectId) : null,
        ...(sacredSix !== wasSacredSix ? { tags: currentTags } : {}),
      }),
    });
    onUpdated();
  };

  if (!task) return null;

  const sc = statusConfig[task.status] || statusConfig.backlog;
  const pc = priorityConfig[task.priority] || priorityConfig.P3;

  return (
    <Sheet open={!!task} onOpenChange={() => onClose()}>
      <SheetContent className="w-[480px] overflow-auto p-0" style={{background: "rgba(13,13,20,0.97)", backdropFilter: "blur(20px)", borderLeft: "1px solid rgba(182,117,245,0.12)"}}>
        {/* Header */}
        <div className="p-6 pb-4">
          <SheetHeader>
            <div className="flex items-start justify-between gap-3">
              <div className="flex-1">
                <p className="text-[11px] text-zinc-600 font-mono mb-1">TASK-{task.id}</p>
                {editing ? (
                  <Input value={title} onChange={(e) => setTitle(e.target.value)} className="bg-zinc-900 border-zinc-700 text-lg font-semibold" />
                ) : (
                  <SheetTitle className="text-zinc-100 text-xl font-semibold leading-tight">{task.title}</SheetTitle>
                )}
              </div>
            </div>
          </SheetHeader>

          {/* Status & Priority Row */}
          <div className="flex items-center gap-2 mt-4">
            {editing ? (
              <>
                <Select value={status} onValueChange={setStatus}>
                  <SelectTrigger className="w-36 bg-zinc-900 border-zinc-700 h-8 text-xs"><SelectValue /></SelectTrigger>
                  <SelectContent>
                    <SelectItem value="backlog">Backlog</SelectItem>
                    <SelectItem value="today">Today</SelectItem>
                    <SelectItem value="in_progress">In Progress</SelectItem>
                    <SelectItem value="blocked">Blocked</SelectItem>
                    <SelectItem value="needs_review">Needs Review</SelectItem>
                    <SelectItem value="done">Done</SelectItem>
                    <SelectItem value="archive">Archive</SelectItem>
                  </SelectContent>
                </Select>
                <Select value={priority} onValueChange={setPriority}>
                  <SelectTrigger className="w-20 bg-zinc-900 border-zinc-700 h-8 text-xs"><SelectValue /></SelectTrigger>
                  <SelectContent>
                    <SelectItem value="high">High</SelectItem>
                    <SelectItem value="med">Med</SelectItem>
                    <SelectItem value="low">Low</SelectItem>
                  </SelectContent>
                </Select>
              </>
            ) : (
              <>
                <Badge variant="outline" className={`text-[11px] ${sc.color} ${sc.bg}`}>{sc.label}</Badge>
                <Badge variant="outline" className={`text-[11px] ${pc.color} ${pc.bg}`}>{task.priority}</Badge>
              </>
            )}
          </div>
        </div>

        <Separator className="bg-[rgba(92,112,255,0.1)]" />

        {/* Properties */}
        <div className="p-6 py-4">
          <div className="grid grid-cols-2 gap-y-3 gap-x-6 text-sm">
            <div>
              <p className="text-[11px] text-zinc-600 uppercase tracking-wider mb-1">Project</p>
              {editing ? (
                <Select value={projectId} onValueChange={setProjectId}>
                  <SelectTrigger className="bg-zinc-900 border-zinc-700 h-8 text-sm"><SelectValue /></SelectTrigger>
                  <SelectContent>
                    <SelectItem value="none">None</SelectItem>
                    {projects.map((p) => (
                      <SelectItem key={p.id} value={String(p.id)}>{p.name}</SelectItem>
                    ))}
                  </SelectContent>
                </Select>
              ) : (
                <p className="text-zinc-300">{task.project_name || "—"}</p>
              )}
            </div>
            <div>
              <p className="text-[11px] text-zinc-600 uppercase tracking-wider mb-1">Owner</p>
              {editing ? (
                <Select value={owner} onValueChange={setOwner}>
                  <SelectTrigger className="bg-zinc-900 border-zinc-700 h-8 text-sm"><SelectValue /></SelectTrigger>
                  <SelectContent>
                    <SelectItem value="Agent">Agent</SelectItem>
                    <SelectItem value="Executive">Executive</SelectItem>
                  </SelectContent>
                </Select>
              ) : (
                <p className="text-zinc-300">{task.owner}</p>
              )}
            </div>
            <div>
              <p className="text-[11px] text-zinc-600 uppercase tracking-wider mb-1">Due Date</p>
              {editing ? (
                <Input type="date" value={dueDate} onChange={(e) => setDueDate(e.target.value)} className="bg-zinc-900 border-zinc-700 h-8 text-sm" />
              ) : (
                <p className="text-zinc-300">{task.due_date ? formatDate(task.due_date) : "—"}</p>
              )}
            </div>
            <div>
              <p className="text-[11px] text-zinc-600 uppercase tracking-wider mb-1">Created</p>
              <p className="text-zinc-500">{timeAgo(task.created_at)}</p>
            </div>
          </div>

          {/* Sacred Six Toggle */}
          {editing ? (
            <div className="mt-3 flex items-center gap-3">
              <button
                onClick={() => setSacredSix(!sacredSix)}
                className={`flex items-center gap-2 px-3 py-1.5 rounded-lg border text-xs font-medium transition-all ${
                  sacredSix
                    ? "bg-[rgba(7,190,184,0.12)] text-[#07BEB8] border-[rgba(7,190,184,0.3)]"
                    : "bg-zinc-900 text-zinc-500 border-zinc-700 hover:border-[rgba(7,190,184,0.2)]"
                }`}
              >
                <span className="text-[10px] font-bold tracking-wide">S6</span>
                {sacredSix ? "Sacred Six ✓" : "Add to Sacred Six"}
              </button>
            </div>
          ) : task.tags ? (
            <div className="mt-3">
              <p className="text-[11px] text-zinc-600 uppercase tracking-wider mb-1.5">Tags</p>
              <div className="flex gap-1.5 flex-wrap">
                {task.tags.split(",").map((tag) => (
                  <Badge key={tag} variant="outline" className={`text-[10px] ${tag === "sacred-six" ? "text-[#07BEB8] border-[rgba(7,190,184,0.3)] bg-[rgba(7,190,184,0.08)]" : "text-zinc-500 border-zinc-700/50 bg-zinc-800/30"}`}>{tag === "sacred-six" ? "S6 Sacred Six" : tag}</Badge>
                ))}
              </div>
            </div>
          ) : null}
        </div>

        <Separator className="bg-[rgba(92,112,255,0.1)]" />

        {/* Description */}
        <div className="p-6 py-4">
          <p className="text-[11px] text-zinc-600 uppercase tracking-wider mb-2">Description</p>
          {editing ? (
            <Textarea value={description} onChange={(e) => setDescription(e.target.value)} placeholder="Add a description..." className="bg-zinc-900 border-zinc-700 text-sm min-h-[100px]" />
          ) : (
            <p className="text-sm text-zinc-400 leading-relaxed whitespace-pre-wrap">
              {task.description || <span className="text-zinc-600 italic">No description</span>}
            </p>
          )}
        </div>

        <Separator className="bg-[rgba(92,112,255,0.1)]" />

        {/* Notes */}
        <div className="p-6 py-4">
          <p className="text-[11px] text-zinc-600 uppercase tracking-wider mb-2">Notes</p>
          {editing ? (
            <Textarea value={notes} onChange={(e) => setNotes(e.target.value)} placeholder="Add notes..." className="bg-zinc-900 border-zinc-700 text-sm min-h-[120px]" />
          ) : (
            <p className="text-sm text-zinc-400 leading-relaxed whitespace-pre-wrap">
              {task.notes || <span className="text-zinc-600 italic">No notes</span>}
            </p>
          )}
        </div>

        {/* Blocked Info */}
        {task.blocked_by && (
          <>
            <Separator className="bg-[rgba(92,112,255,0.1)]" />
            <div className="p-6 py-4">
              <div className="bg-red-500/5 border border-red-500/20 rounded-lg p-3">
                <p className="text-[11px] text-red-400 uppercase tracking-wider mb-1">Blocked By</p>
                <p className="text-sm text-red-300">Task #{task.blocked_by}</p>
                {task.blocked_reason && <p className="text-xs text-zinc-500 mt-1">{task.blocked_reason}</p>}
              </div>
            </div>
          </>
        )}

        {/* Actions */}
        <div className="p-6 pt-2">
          {editing ? (
            <div className="flex gap-2">
              <Button onClick={handleSave} className="flex-1 h-9 bg-[#B675F5] hover:bg-[#a060e0] text-[#0D0D14] font-semibold border-0 glow-lavender">Save Changes</Button>
              <Button variant="outline" onClick={() => setEditing(false)} className="flex-1 h-9 border-[rgba(182,117,245,0.15)] hover:bg-[rgba(182,117,245,0.06)]">Cancel</Button>
            </div>
          ) : (
            <Button variant="outline" onClick={() => setEditing(true)} className="w-full h-9 border-[rgba(182,117,245,0.15)] hover:bg-[rgba(182,117,245,0.06)] hover:border-[#B675F5] hover:text-[#B675F5] transition-all">
              Edit Task
            </Button>
          )}

          {/* Timestamps */}
          <div className="flex items-center justify-between mt-4 text-[10px] text-zinc-700">
            <span>Updated {timeAgo(task.updated_at)}</span>
            {task.completed_at && <span>Completed {timeAgo(task.completed_at)}</span>}
          </div>
        </div>
      </SheetContent>
    </Sheet>
  );
}
