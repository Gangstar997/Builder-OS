# Builder OS — Technical Architecture & Hook Reference

**Author:** Babu Singh  
**Runtime:** Cross-Platform PowerShell (`pwsh` 7+ on macOS/Linux/Windows, or Windows PowerShell 5.1+) / .NET (`System.Security.Cryptography.SHA256`) + Git + POSIX Hook Shim (`scripts/invoke-hook.sh`)  
**External Dependencies:** Zero

---

## 1. Execution & Interception Pipeline

![Hook Enforcement Pipeline](../assets/hook-enforcement-flow.svg)

Builder OS enforces deterministic governance around AI coding agents using `.agents/hooks.json` (`governance-gate`). Every mutating tool invocation is evaluated locally on disk before execution and recorded afterward:

```text
  Tool Call (write_file | edit_file | run_command | *)
         │
         ▼
  ┌──────────────────────────────────────────────────────────┐
  │ PreToolUse Hook (.agents/hooks.json -> 15s timeout)      │
  │ Script: scripts/verify-approval.ps1                      │
  └──────┬─────────────────────────────┬─────────────────────┘
         │ run_command                 │ write_file / edit_file
         ▼                             ▼
  Gate 4 Pattern Check         Path Classification (Normalized /)
   ├─ git push / npm publish    ├─ /docs/drafts/, /docs/*.md, /templates/, /tests/ -> ALLOW
   ├─ rm -rf / mkfs. / dd       ├─ Protected (.agents/, .claude/, .codex/,
   ├─ rmdir /s / Remove-Item       scripts/, registers/, AGENTS.md, CLAUDE.md, outside wsRoot) -> ASK
   ├─ drop database / table     ├─ Unmapped / unknown mutating tool -> ASK (Fail Closed)
   ├─ format <drive>: / net user
   └─> force_ask (else allow)   └─ /projects/<name>/src/
                                   │
                                   ├─ Look up active, non-expired token
                                   │  in registers/approval-register.json
                                   │  covering target file path
                                   │   └─ Missing/expired ─> ASK
                                   │
                                   └─ Verify spec SHA-256 via verify-hash.ps1
                                       ├─ Hash matches     ─> ALLOW
                                       └─ Hash mismatch    ─> DENY (Gate 3 Lock)
         │
         ▼
  Tool Executes (when allowed / authorized)
         │
         ▼
  ┌──────────────────────────────────────────────────────────┐
  │ PostToolUse Hook (.agents/hooks.json -> 10s timeout)     │
  │ Script: scripts/audit-action.ps1                         │
  │ Appends UTF-8 JSON line to audit/audit-log.jsonl         │
  └──────────────────────────────────────────────────────────┘
```

### Decision Semantics (`scripts/verify-approval.ps1`)
| Decision | Trigger Condition | Outcome |
| :--- | :--- | :--- |
| `allow` | Safe command, read-only tools, drafting `docs/`/`templates/`/`tests/`, or `src/` write backed by a valid non-expired token + matching spec SHA-256 | Executes without blocking |
| `ask` | Write to `projects/<name>/src/` without a valid token, edits to protected OS control-plane/hook/script/register paths or outside-workspace paths, unmapped/unknown mutating tools, or corrupt/unreadable payload/plan (fail closed) | Prompts the Project Owner |
| `force_ask` | Command matching one of the 8 Gate 4 destructive/external regex patterns | Hard confirmation escalation to Project Owner |
| `deny` | Active token exists, but `specPath` SHA-256 does not match `documentSha256` (checked dynamically; does not mutate `approval-register.json`) | Blocked immediately (`SECURITY LOCK (Gate 3)`) |

> **Scope Note (`allowedCommands` & `PostToolUse`):** `grant-approval.ps1` records `allowedCommands` as advisory token metadata; `verify-approval.ps1` checks `run_command` against the 8 `$destructivePatterns` (`git push`, `npm publish`, `rmdir /s`, `Remove-Item.*-Recurse.*-Force`, `drop database`, `drop table`, `format [a-zA-Z]:`, `net user`). Meanwhile, `PostToolUse` (`audit-action.ps1`) matches `*` and logs every executed tool call.

---

## 2. Deterministic Cryptographic Hashing (`scripts/verify-hash.ps1`)

Git `core.autocrlf` differences across environments frequently invalidate naive file hashes. `verify-hash.ps1` guarantees deterministic hashes by:
1. Reading raw file text (`[System.IO.File]::ReadAllText`).
2. Normalizing all `\r\n` and `\r` line endings to `\n` (`LF`).
3. Encoding as UTF-8 bytes and hashing with `System.Security.Cryptography.SHA256`.
4. Outputting a 64-character lowercase hexadecimal digest.

---

## 3. On-Disk Project State & Registers

Each project under `projects/<project-name>/` is scaffolded from `templates/standard-project/` and maintains its complete state on disk so sessions never depend on chat memory:

| File | Schema / Role |
| :--- | :--- |
| `registers/project-register.json` | Lifecycle stage (`IDEA`, `PRD` / `SPECIFY` in `-Bootstrap`, `ARCHITECT`, `BUILD` / `TEST`, `RELEASE`), version, and owner |
| `registers/spec-register.json` | Registered specifications (`specPath`, expected `documentSha256`, `LOCKED` status) |
| `registers/decision-register.json` | Indexed Architecture Decision Records (`docs/adr/`) |
| `registers/task-register.json` | Atomic task breakdown (`TASK-001`..`TASK-NNN`) and completion status |
| `registers/approval-register.json` | Scoped execution tokens issued by `scripts/grant-approval.ps1` |
| `audit/audit-log.jsonl` | Chronological project-level audit events |

### Task Approval Token Format (`scripts/grant-approval.ps1`)
Tokens are written atomically via temp file + `Move-Item` into `registers/approval-register.json`:

```json
{
  "approvalId": "APP-TASK-001-20261202-043000",
  "projectId": "my-service",
  "taskId": "TASK-001",
  "specPath": "docs\\02-architecture.md",
  "documentSha256": "<64-char-sha256>",
  "allowedFiles": ["src\\index.ts", "tests\\index.test.ts"],
  "allowedCommands": ["npm test", "npm run test", "pytest"],
  "status": "ACTIVE",
  "authorizedBy": "ProjectOwner",
  "timestampUtc": "2026-12-02T04:30:00.0000000Z",
  "expiresAtUtc": "2026-12-02T12:30:00.0000000Z"
}
```

---

## 4. Multi-Project Isolation & Context Switching

![Lifecycle and Workspace Isolation](../assets/lifecycle-and-isolation.svg)

- **Single Active Context (`.agents/active-context.json`):** Stores `{ "activeProject": "<name>|null", "updatedAtUtc": "...", "updatedBy": "..." }` via atomic write in `switch-project.ps1`, `new-project.ps1`, `import-project.ps1`, and `delete-project.ps1`.
- **Canonical Path Containment:** `status-project.ps1`, `switch-project.ps1`, `study-project.ps1`, `export-project.ps1`, `import-project.ps1`, and `delete-project.ps1` validate project names against `^[a-zA-Z0-9_\-]+$` and verify canonical `GetFullPath()` containment inside `projects/` before touching the filesystem.
- **Same-Chat Isolation Rule:** Agents refuse implicit cross-project bleed and require explicit confirmation + `/switch <project-name>` before changing project context mid-session.

---

## 5. Separated Export & Cross-Machine Import

`scripts/export-project.ps1` separates deliverable code from OS governance artifacts into two sibling directories under `<destination>\<project-name>\`:
- `release\` — Clean runnable application files (`src/`, `tests/`, configs, etc.) with **zero** OS governance clutter (`docs/`, `registers/`, `audit/`, `.agents/`, `AGENTS.md` stripped).
- `<project-name>\` — Complete governance memory (`docs/`, `registers/`, `audit/`, `.agents/rules.json`, `AGENTS.md`).
- Root `export-manifest.json` & `README.md` — Records `projectName`, `lifecycleStage`, `tasksSummary`, and `lockedSpecHashes`.

`scripts/import-project.ps1` restores both trees into `projects/<project-name>`, syncs fresh host `.agents/rules.json` rules, validates every locked spec hash (flagging `[DRIFT]` immediately if tampered), and prints a live state summary.

---

## 6. Gate 0 Legacy & Imported Codebase Onboarding

`scripts/study-project.ps1` scans any project in `projects/<name>/` and classifies it as either:
- **`NATIVE_OS`:** Verifies specification hashes and prints immediate crash-recovery resumption guidance.
- **`EXTERNAL_OR_INCOMPLETE`:** Refuses implementation until explicit Project Owner Study Permission is granted. Passing `-Bootstrap` initializes the 5 standard registers, governance directories, `00-constitution.md`, `ADR-001-template.md`, and local Git repository without overwriting existing application source code.

---

## 7. Operational Help (`/help`) & Automated Gate-Sync Git Versioning

- **Command Reference (`.agents/workflows/help.md`):** Invoking `/help` outputs the full operational command reference (`/new`, `/status`, `/switch`, `/study`, `/export`, `/import`, `/delete`, `/help`), the Gate `0`–`5` lifecycle + `DELTA-*` workflow, and Git/GitHub automation rules.
- **Isolated Per-Project `.git` & Automated Gate Checkpoints (`Rule 13`):** Startup remote verification (`CONNECTED:` vs. `NOT_CONNECTED`) is script-enforced in `new-project.ps1` and `status-project.ps1`. Each project under `projects/<name>/` maintains an isolated `.git` repository on `main`; once `origin` is linked, milestone commits/pushes after **Gate 1 PRD lock**, **Gate 2 Architecture lock**, **passing Gate 3 TDD tasks**, and **approved `DELTA-*` revisions** are agent-orchestrated under **AGENTS.md Rule 13** and `.agents/workflows/help.md` (with `git push` gated by Gate 4 `force_ask` and offline commits queued locally). After pushes or doc updates, a fast read-only sanity check (`git status -sb`, `git ls-remote origin`, `test-workflows.ps1`) runs and reports findings directly without triggering automatic edit/push loops.

---

## 8. Structured Iterative Discovery Protocol (`Core Rule 14`)

Before locking Gate 1 (`docs/01-prd.md`) or accepting any `DELTA-*` scope change, agents enforce **Core Rule 14** across `/new`, `/study`, and mid-build revisions:
- **Dual-Layer Clarity:** Every question, option, and trade-off includes a plain-language summary paired with a `[Tech: ...]` technical specification tag.
- **Dynamic Option UX:** Options scale dynamically (`N` relevant items—never capped at 3–4), marked `[Single-Select]` or `[Multi-Select]`, formatted as `[ ] 1.`..`[ ] N.` checkboxes ending with `[ ] Custom: <type your own requirement or override>` and a copy-ready **Quick-Reply Template** (`Q1: [...] | Q2: [...] | Custom: ...`).
- **Pre-Lock Completeness Gate:** A single round never ends brainstorming; agents conduct follow-up rounds auditing ambiguities, failure edge cases, security/data boundaries, and explicit `NG-*` Non-Goals until 100% clarity is confirmed by the Project Owner.
---

## 9. Multi-Tool Data Plan, Auto-Detection & Fail-Closed Bridge (`v2.0.0`)

Builder OS separates core governance policy (`scripts/verify-approval.ps1`, `scripts/audit-action.ps1`, `registers/`, SHA-256 spec locks) from harness-specific conventions using a single declarative data plan ([.agents/harness-plan.json](../.agents/harness-plan.json)) and shared loader ([scripts/harness-lib.ps1](../scripts/harness-lib.ps1)):

- **Declarative Tool Profiles:** `antigravity`, `claude-code`, `codex`, `openclaw`, `hermes`, and a fail-closed `custom` template declare auto-detection signals (`envVars`, `workspaceMarkers`, `cliCommands`), instruction targets, hook format, `toolMap` categories (`shell_exec`, `file_write`, `file_edit`, `read_only`), `modelTiers` (`reasoning`, `fast`), and honest capability levels:
  - `native-pre-post` (`antigravity`, `claude-code`): deterministic `PreToolUse` interception and `PostToolUse` logging (`force_ask` escalates to `ask` on 3-state adapters).
  - `cli-bridge` (`codex`): shared `AGENTS.md` + `.codex/builder-os-bridge.json`; native editor `PreToolUse` blocking is not assumed unless invoked through the CLI bridge.
  - `rule-only` (`openclaw`, `hermes`, `custom`): advisory instruction rules + explicit CLI governance scripts; generated files clearly declare no native `PreToolUse` hook blocking.
- **Canonical Bridge & Fail-Closed Hardening:** `scripts/verify-approval.ps1` normalizes incoming payloads (Antigravity `toolCall`, Claude Code `tool_name`/`tool_input` including `MultiEdit`, or canonical bridge JSON), checks **every** target path, blocks silent agent writes to OS control-plane paths (`.agents/`, `.claude/`, `.codex/`, `.openclaw/`, `.hermes/`, `scripts/`, `registers/`, `AGENTS.md`, `CLAUDE.md`) and out-of-workspace targets (`ask`), and fails closed (`ask`) on unknown/unmapped tools or corrupted `harness-plan.json`.
- **On-Demand Setup & Untrusted Isolation:** `scripts/setup-harness.ps1` runs `-DetectOnly` or generates tool setup artifacts directly from `.agents/harness-plan.json`. `export-project.ps1` strips all harness setup files from `release/`, `import-project.ps1` strips untrusted source hooks instead of executing or trusting them, and `study-project.ps1` flags external hook files as `[UNTRUSTED_HOOKS_IGNORED]`.
- **Cross-OS Compatibility (`Windows`, `macOS`, `Linux`):**
  - `scripts/invoke-hook.sh` (`#!/bin/sh`, strict `LF`, executable) resolves `pwsh` first with Windows `powershell.exe` fallback, emitting clean fail-closed `ask` JSON if no PowerShell runtime is installed; `.agents/hooks.json` and generated `.claude/settings.json` invoke hooks without hardcoded Windows-only `\` or missing-`pwsh` silent failures.
  - All core `.ps1` scripts normalize incoming Windows/POSIX paths (`specPath`, `allowedFiles`, `Join-Path` segments with `/`), enforce OS-aware file matching (`OrdinalIgnoreCase` on Windows, `Ordinal` on POSIX), guard POSIX destructive commands (`rm -rf`, `mkfs.`, `dd if=...of=/dev/`, `chmod -R 777 /`) at Gate 4, and lock `LF` endings via `.gitattributes`.
