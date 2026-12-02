# Workflow: `/status [project-name]` & `/switch <project-name>`

**Trigger:** `/status [project-name]`, `/status -all`, `/switch <project-name>`  
**Role Authority:** All Agents & Project Owner  
**Supporting Scripts:** `scripts/status-project.ps1`, `scripts/switch-project.ps1`  

---

## 1. Description & Purpose
The `/status` workflow reconstructs the true, verifiable state of an initiative directly from on-disk registers and specifications. It functions as the primary **Session-Crash Recovery & Context Synchronization** tool, allowing any agent or user in a fresh session to understand the exact lifecycle stage, task progress, spec integrity, and next step without relying on conversational memory.

The `/switch` workflow explicitly sets the active project context in `.agents/active-context.json`, eliminating guessing when multiple projects exist in `projects/`.

---

## 2. Multi-Project Isolation & Safety Principles
1. **Zero Guessing on Target:** When multiple projects exist in `projects/`, commands and agents must never guess the target project based on arbitrary directory order. Operations default strictly to `.agents/active-context.json` or require explicit `-Name <project>`.
2. **Context Switching:** `/switch <project-name>` safely verifies that the target exists in `projects/` and updates the active context atomically.
3. **Session-Crash Reconstruction:** In the event of a PC shutdown or cleared chat history, running `/status` inspects on-disk registers, computes live SHA-256 spec hashes, and determines the exact next recommended action.

---

## 3. Workflow Procedure

### 3.1 Inspecting Project State (`/status [project-name]`)
1. Reads `registers/project-register.json` for stage (`IDEA`, `PRD`, `ARCHITECT`, `TEST`, `RELEASE`), owner, and version.
2. Evaluates `registers/spec-register.json` using `scripts/verify-hash.ps1`:
   - Confirms approved PRDs and Architecture are intact (`[VERIFIED_LOCKED]`).
   - Flags any tampering or drift immediately (`[DRIFT_DETECTED]`).
3. Evaluates `registers/task-register.json` and `registers/approval-register.json`:
   - Summarizes task completion counts.
   - Detects active or expired PO Task Approval Tokens.
4. Outputs the **Next Recommended Step** guiding the user or agent on what needs to happen next.

### 3.2 Workspace Overview (`/status -all`)
1. Scans all directories under `projects/`.
2. Displays a consolidated table showing Stage, Version, Task Progress, Spec Integrity, and marks the currently `[ACTIVE]` project.

### 3.3 Switching Projects (`/switch <project-name>`)
1. Validates that `<project-name>` exists and is contained within `projects/`.
2. Atomically writes the updated context to `.agents/active-context.json`.

---

## 4. Invocation Examples

```powershell
# Reconstruct state of the current active project:
powershell -File scripts/status-project.ps1

# Inspect all projects in the workspace:
powershell -File scripts/status-project.ps1 -All

# Reconstruct state of a specific project:
powershell -File scripts/status-project.ps1 -Name "mining-roster"

# Switch active project context:
powershell -File scripts/switch-project.ps1 -Name "pilot-cli"
```
