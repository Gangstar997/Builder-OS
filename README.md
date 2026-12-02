<div align="center">

# Builder OS

**A deterministic, human-governed operating system for AI software engineering.**

*Zero external dependencies. Cryptographic specification locks. Scoped approval tokens. Crash-recoverable on-disk state.*

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Platform: Windows PowerShell 5.1+](https://img.shields.io/badge/Platform-Windows%20PowerShell%205.1%2B-012456.svg)](#quick-start)
[![Dependencies: Zero](https://img.shields.io/badge/Dependencies-Zero-brightgreen.svg)](#why-builder-os)
[![Author: Babu Singh](https://img.shields.io/badge/Author-Babu%20Singh-black.svg)](#author--license)

</div>

---

AI coding assistants are fast—until they silently overwrite requirements, drift away from your architecture, lose context after a terminal crash, touch files outside the task, or run a destructive shell command.

Prompting *"please follow the PRD and write tests first"* is a wish, not an engineering control.

**Builder OS** turns AI software delivery into a **filesystem-enforced, cryptographically verifiable engineering pipeline** under the sole authority of the **Project Owner (Human User)**. It pairs role-separated AI agents (`PROPOSE` vs. `EXECUTE`) with native `PreToolUse` / `PostToolUse` hooks, LF-normalized SHA-256 spec locks, time-bounded file-scoped approval tokens, and atomic on-disk registers—with **zero external runtime dependencies**.

---

## Why Builder OS?

| Failure Mode in Unstructured AI Coding | How Builder OS Prevents It |
| :--- | :--- |
| **Spec Drift & Silent Rewrites** | Approved PRDs & Architectures are SHA-256 locked in `registers/spec-register.json`. Modifying a locked spec revokes active code approvals with a `SECURITY LOCK (Gate 3)` `deny`. |
| **Unapproved Code & Scope Creep** | Writes to `projects/<name>/src/` require an active, unexpired token in `registers/approval-register.json` matching the exact file path (`allowedFiles`). |
| **Approval Fatigue** | Once the Project Owner issues a scoped token via `grant-approval.ps1`, the agent executes tests and edits within declared files autonomously until expiry. |
| **Context Amnesia Across Crashes** | All project state lives on disk across 5 JSON registers + append-only `audit/audit-log.jsonl`. Running `/status` (`status-project.ps1`) reconstructs exact stage, hashes, tasks, and next steps. |
| **Blind Edits on Legacy Codebases** | **Gate 0 (`sdd-study` + `study-project.ps1`)** classifies external/incomplete repos and blocks code edits until explicit Study Permission is granted. |
| **Destructive Shell Commands** | `verify-approval.ps1` intercepts `run_command` and escalates `git push`, `npm publish`, `rmdir /s`, `Remove-Item ... -Recurse -Force`, `drop table`, `drop database`, `format`, and `net user` to `force_ask`. |
| **Cross-Project Bleeding** | Projects run in isolated sandboxes under `projects/<name>/`, tracked atomically in `.agents/active-context.json` with canonical path-traversal guards. |

---

## How It Works Under the Hood

```text
                       ┌──────────────────────────────────┐
                       │      Project Owner (Human)       │
                       │  Authorizes Gates 0-5 & Tokens   │
                       └────────────────┬─────────────────┘
                                        │ grant-approval.ps1 (SHA-256 + AllowedFiles)
                                        ▼
  ┌──────────────────────────────────────────────────────────────────────────────┐
  │                       .agents/hooks.json (governance-gate)                   │
  │                                                                              │
  │   Tool Call ──▶ PreToolUse (verify-approval.ps1) ──▶ [allow|ask|force_ask|deny]
  │                      │                                                       │
  │                      ├─ run_command ─▶ Gate 4 Destructive Pattern Check      │
  │                      ├─ docs/ / tests/ / .agents/ ─▶ Autonomous Drafting/TDD │
  │                      └─ projects/<p>/src/ ─▶ Token Scope + LF SHA-256 Check  │
  │                                                                              │
  │   After Tool ─▶ PostToolUse (audit-action.ps1) ───▶ audit/audit-log.jsonl    │
  └──────────────────────────────────────────────────────────────────────────────┘
                                        │
                                        ▼
  projects/<name>/
   ├── docs/       (00-constitution.md, 01-prd.md, 02-architecture.md, adr/, deltas/, drafts/)
   ├── registers/  (project-register.json, spec-register.json, decision-register.json,
   │                task-register.json, approval-register.json)
   ├── src/        (Production code — gated by PreToolUse hook)
   ├── tests/      (TDD Red-Green-Refactor test suites)
   └── audit/      (Append-only JSONL execution & review trail)
```

For full schema details, hook JSON payloads, and line-ending normalization internals, see [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

---

## First-Run Onboarding & GitHub Remote Gate

Whenever a user opens a new session, shares a new project idea, or initializes a project, **Builder OS** greets them cleanly under the **Onboarding Greeting Rule** ([AGENTS.md](AGENTS.md) Rule 12):

> *"Hey there, it's BuilderOS — your human-governed AI Development Organization OS. How can I help you today?"*

BuilderOS briefly introduces its core guarantees (SHA-256 spec-locking, pre-write approval hooks, strict TDD gates, and multi-project isolation) and enforces the **Mandatory GitHub Remote Gate** during `/new` (`new-project.ps1`) and before Gate 1 (`status-project.ps1`):
- Checks `git remote get-url origin` (`CONNECTED: <url>` vs. `NOT_CONNECTED`) and `gh auth status`.
- Explains upfront why a remote repository is required before locking specs or writing code:
  1. **Immutable Version History:** Locked PRD/Architecture hashes, `DELTA` changes, and passing TDD milestones are backed up safely.
  2. **Disaster & Crash Protection:** Prevents loss of code, registers, or audit trails across machines or session resets.
- Offers automatic `gh` repo creation/linking or manual URL linking (`https://github.com/<username>/<repo>.git`) with non-blocking `-SkipGitHubPrompt` / CI detection.
- Once `origin` is connected inside the project's isolated `.git` (`projects/<name>/`), BuilderOS automatically commits and pushes milestone checkpoints after Gate 1 lock, Gate 2 lock, passing Gate 3 TDD tasks, and approved `DELTA-*` updates (queueing locally if offline). Run `/help` anytime for the full interactive reference.
- During `/new`, `/study`, and `DELTA-*` discovery, **Core Rule 14** enforces Dual-Layer clarity (plain explanation + `[Tech: ...]`), unbounded dynamic `[ ] 1.` options (`[Single-Select]`/`[Multi-Select]` + `[ ] Custom: ...` + Quick-Reply Templates), multi-round confirmation of edge cases and `NG-*` Non-Goals, and Proactive Partner Advisory before locking any spec.

---

## Six Hard Governance Gates

Defined in [.agents/rules/01-governance-gates.md](.agents/rules/01-governance-gates.md) and enforced across skills, workflows, and scripts:

| Gate | Name | Enforcement Mechanism |
| :--- | :--- | :--- |
| **Gate 0** | Study Permission on External / Incomplete Code | `study-project.ps1` classifies unknown repos as `EXTERNAL_OR_INCOMPLETE`; agents strictly refuse edits without PO authorization. |
| **Gate 1** | PRD & Requirements Sign-Off | `docs/01-prd.md` with Gherkin acceptance criteria hashed & locked in `registers/spec-register.json`. |
| **Gate 2** | System Architecture & ADR Sign-Off | `docs/02-architecture.md` & `docs/adr/` hashed & bound before task decomposition. |
| **Gate 3** | Scope & Specification Drift Lock | `verify-approval.ps1` runs `verify-hash.ps1` before every `src/` write; hash mismatch triggers `deny`. |
| **Gate 4** | Destructive & External Shell Interception | `verify-approval.ps1` inspects every `run_command` and returns `force_ask` on destructive or outbound actions. |
| **Gate 5** | Production Release Sign-Off | Clean separated export via `export-project.ps1` (`release/` code + governance memory + `export-manifest.json`). |

---

## Role-Separated AI Organization

Builder OS enforces strict separation between **Planning (`PROPOSE`)**, **Execution (`EXECUTE`)**, and **Independent Scrutiny** ([.agents/subagents/](.agents/subagents)):

| Role | Department | Permission | Responsibility & Guardrails |
| :--- | :--- | :--- | :--- |
| `chief-ai` | Executive Coordination | `PROPOSE` | Orchestrates lifecycle stages and gate submissions; cannot approve its own proposals. |
| `product-lead` | Product & Research | `PROPOSE` | Elicits specs and authors PRDs (`sdd-clarify`, `sdd-prd`) in `docs/drafts/`; cannot write code. |
| `chief-architect` | Architecture | `PROPOSE` | Designs system blueprints and ADRs (`sdd-architecture`); cannot mutate the PRD or write `src/`. |
| `tech-lead` | Engineering | `EXECUTE` | Implements via strict Red-Green-Refactor (`sdd-tdd`); restricted to active token's `allowedFiles`. |
| `adversarial-critic` | Independent Review | `PROPOSE` | Red-teams PRDs, architecture, and code (`sdd-adversarial-review`); immune to censorship, reports directly to PO. |
| `security-auditor` | Independent Review | `PROPOSE` | Verifies SHA-256 hashes, audit logs, and zero-secrets boundaries; read-only authority reporting to PO. |

On-demand specialist blueprints are included in [.agents/subagent-templates/](.agents/subagent-templates): `database-architect`, `devops-engineer`, and `penetration-tester`.

---

## Built-In Operational Commands & Scripts

Every workflow in [.agents/workflows/](.agents/workflows) is backed by an atomic, path-validated PowerShell script in [scripts/](scripts):

| Slash Command | Backing Script | Capability |
| :--- | :--- | :--- |
| `/new` | `scripts/new-project.ps1` | Scaffolds an isolated `projects/<name>/` workspace from `templates/standard-project/`, initializes Git (`core.longpaths true`), and switches active context. |
| `/status` | `scripts/status-project.ps1` | Reconstructs live project state from registers, detects spec hash drift, tracks active tokens, and prints the exact next step (`-All`, `-Json`). |
| `/switch` | `scripts/switch-project.ps1` | Atomically updates `.agents/active-context.json` to prevent cross-project collisions. |
| `/study` | `scripts/study-project.ps1` | Scans external/legacy or native projects, enforces Gate 0, and supports `-Bootstrap` to overlay native OS governance non-destructively. |
| `/export` | `scripts/export-project.ps1` | Produces a dual-folder portable export: clean `release/` application code + `<project>/` governance memory + `export-manifest.json`. |
| `/import` | `scripts/import-project.ps1` | Restores an exported project into `projects/<name>/`, syncs fresh host OS rules, and verifies SHA-256 integrity (`[DRIFT]` alert on mismatch). |
| `/delete` | `scripts/delete-project.ps1` | Enforces canonical containment, displays file/size summary, requires `YES` confirmation, handles Windows read-only `.git` objects, and audits removal. |
| `/help` | `.agents/workflows/help.md` | Displays interactive reference for all slash commands, Governance Gates (`0`–`5` + `DELTA-*`), and automated GitHub checkpoint rules. |
| — | `scripts/verify-hash.ps1` | Computes deterministic LF-normalized UTF-8 SHA-256 digests. |
| — | `scripts/grant-approval.ps1` | Issues time-bounded Task Approval Tokens bound to a specification hash and target file manifest. |

---

## Repository Structure

```text
builder-os/
├── AGENTS.md                       # Core Rules 1-14 & slash-command registry
├── README.md                       # Project documentation
├── LICENSE                         # MIT License (Babu Singh, 2026)
├── docs/
│   └── ARCHITECTURE.md             # Deep-dive hook pipeline & register schemas
├── .agents/
│   ├── active-context.json         # Active workspace project pointer
│   ├── hooks.json                  # PreToolUse & PostToolUse engine configuration
│   ├── rules/                      # Constitution, governance gates, security rules
│   ├── skills/                     # 6 native SDD skills (clarify, prd, architecture, tdd, adversarial-review, study)
│   ├── subagents/                  # 6 active role definitions
│   ├── subagent-templates/         # 3 specialist role blueprints
│   └── workflows/                  # Operational workflows (/delete, /export, /help, /import, /status, /study)
├── scripts/                        # 14 zero-dependency PowerShell governance & test scripts
├── templates/
│   └── standard-project/           # Clean project scaffold with 5 JSON registers & ADR template
└── projects/                       # Sandboxed per-initiative workspaces
```

---

## Quick Start

### Prerequisites
- Windows 10 / 11 with **PowerShell 5.1+** (or PowerShell 7+)
- **Git** (`core.longpaths` recommended for deep paths)

### 1. Clone and Verify the Engine
Run both isolated, zero-residue self-test suites immediately after cloning:

```powershell
git clone <your-repo-url> builder-os
cd builder-os

powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\test-governance.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\test-workflows.ps1
```

- `test-governance.ps1` verifies SHA-256 computation, project scaffolding, approval token issuance, and all 5 `PreToolUse` hook decisions (`allow`, `ask`, `force_ask`, and Gate 3 `deny` on tampered spec).
- `test-workflows.ps1` runs 14 end-to-end tests across `/export`, `/import`, `/delete`, `/study`, `/status`, `/switch`, path traversal rejection, `[DRIFT]` tamper detection, and audit logging.

### 2. Create an Isolated Project & Link GitHub
```powershell
# Interactive startup (prompts to link empty GitHub repo or auto-create via gh)
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\new-project.ps1 -Name "payments-api"

# Or link directly / skip prompt in CI
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\new-project.ps1 -Name "payments-api" -RepoUrl "https://github.com/<username>/payments-api.git"
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\new-project.ps1 -Name "payments-api" -SkipGitHubPrompt
```

### 3. Lock Specifications & Grant a Scoped Task Token
After authoring `projects/payments-api/docs/02-architecture.md` and obtaining Project Owner sign-off:

```powershell
# Inspect spec SHA-256 hash
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\verify-hash.ps1 -FilePath ".\projects\payments-api\docs\02-architecture.md"

# Issue an 8-hour scoped execution token bound to the locked architecture hash
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\grant-approval.ps1 `
  -Project "payments-api" `
  -TaskId "TASK-001" `
  -SpecFile "docs\02-architecture.md" `
  -Files "src\ledger.ts","tests\ledger.test.ts"
```

### 4. Reconstruct State After Any Crash or New Session
```powershell
# Detailed state reconstruction for the active project
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\status-project.ps1

# Bird's-eye table of every project in the workspace
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\status-project.ps1 -All
```

### 5. Export Clean Deliverable Code + Full Governance Memory
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\export-project.ps1 -Name "payments-api" -Destination "C:\exports"
```
This outputs `C:\exports\payments-api\release\` (clean application code with zero governance files) alongside `C:\exports\payments-api\payments-api\` (portable docs, registers, and audit trail) plus `export-manifest.json`.

---

## Core Operating Rules (1–14)

Enforced workspace-wide via [AGENTS.md](AGENTS.md):
1. **Human Authority** — Project Owner holds sole sign-off on destructive, architectural, and release actions.
2. **Lean Role Operation** — Agents operate strictly within assigned role boundaries.
3. **Spec-Driven Development** — No production code without an approved PRD, Architecture, and active approval token.
4. **Independent Audit Immunity** — Review findings from Adversarial Critic and Security Auditor cannot be altered or suppressed.
5. **Path & Environment Discipline** — Initiatives live isolated inside `projects/<name>/`.
6. **Study Gate on External Code** — Zero edits on external/incomplete code without explicit PO Study Permission.
7. **Multi-Project Isolation & Disambiguation** — Never guess target projects; honor `.agents/active-context.json`.
8. **Same-Chat Project Switch Protocol** — Prompt to start a clean chat on project switch unless explicitly confirmed + `/switch`.
9. **Crash & State Reconstruction** — Always reconstruct state from on-disk registers via `/status`.
10. **Lean Implementation** — Prefer built-in standard capabilities over extra files, wrappers, or bloated dependencies.
11. **Post-Task Review & Debt Check** — Verify passing tests and audit touched files for dead code or shortcuts before completion.
12. **Onboarding Greeting Rule** — Greet new sessions and project ideas as BuilderOS, summarize core guardrails, and invite the Project Owner's idea.
13. **Mandatory GitHub Remote & Automated Gate-Sync Rule** — Verify `origin` is connected at `/new` and before Gate 1; each project maintains isolated `.git` under `projects/<name>/`, auto-committing & pushing Gate 1, Gate 2, Gate 3 TDD tasks, and `DELTA-*` checkpoints (queueing locally if offline).
14. **Dual-Layer, Dynamic-Option & Iterative-Clarity Discovery Rule** — Present questions/trade-offs in plain language + `[Tech: ...]`, provide unbounded dynamic `[ ] 1.` checkboxes (`[Single-Select]`/`[Multi-Select]` + `[ ] Custom: ...` + Quick-Reply Template), iterate until edge cases and `NG-*` Non-Goals are confirmed before locking specs, and offer Proactive Partner Advisory.

---

## Author & License

Designed and authored by **Babu Singh**.  
Released under the [MIT License](LICENSE).
