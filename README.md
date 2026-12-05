<div align="center">

![Builder OS — Hook-Enforced Governance & SHA-256 Locks for AI Coding](assets/builder-os-banner.png)

# Builder OS

**A human-governed workspace OS that keeps AI coding assistants honest, minimal, and on-spec.**

*Zero external dependencies. Locked specifications. Scoped file approvals. Minimal tests-first code. Portable project memory.*

[![Version: 2.0.0](https://img.shields.io/badge/Version-2.0.0-6f42c1.svg)](CHANGELOG.md)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Platform: Windows PS 5.1+ | macOS/Linux pwsh 7+](https://img.shields.io/badge/Platform-Win%20PS%205.1%2B%20%7C%20macOS%2FLinux%20pwsh%207%2B-012456.svg)](#quick-start)
[![Dependencies: Zero](https://img.shields.io/badge/Dependencies-Zero-brightgreen.svg)](#why-prompt-only-ai-coding-fails-and-how-builder-os-solves-it)
[![Author: Babu Singh](https://img.shields.io/badge/Author-Babu%20Singh-black.svg)](#author--license)

</div>

---

## 🧭 Overview

**Builder OS** is a human-governed agent system built to keep AI coding reliable, focused, and on track from start to finish.

Instead of letting an AI assistant drift, forget earlier decisions, or make messy changes as your project grows, Builder OS gives your workflow clear rules, specialized roles, independent checks, and saved progress on disk—while keeping **you** in control of key decisions.

> **Built like a Formula 1 chassis, not a heavy truck:** Builder OS keeps its own active rule footprint ultra-lean (~39 lines, ~2.4k tokens) so 98% of your AI's context window and focus stay dedicated to architecting, coding, and verifying your most complex full-stack systems—without context bloat or hallucination.

### What It Solves (And Why It Matters)
- 🧠 **Stops AI from forgetting or breaking working code:** Long sessions and chat resets often make AI lose track of earlier decisions and break what already worked.
- ✂️ **Stops overcoding and bloated edits:** Where a 1-line fix is enough, unguided AI can write 10–80 extra lines, add unwanted wrappers, or overcomplicate simple code.
- 🎯 **Stops silent changes and scope creep:** AI can quietly alter requirements, touch unrelated files, or run risky commands without checkpoints.
- 🔍 **Catches blind spots early:** Relying on a single AI pass misses security risks, edge cases, and flawed assumptions.

### What Our Agent System Does
- **Clarifies Before Building:** Asks crisp questions in plain language (paired with `[Tech: ...]` notes) and pins down edge cases and non-goals before locking requirements.
- **Splits Work Across Specialized Roles:** Separates coordination, product requirements, architecture, and hands-on coding so responsibilities stay clean.
- **Runs Independent Review & Security Checks:** A dedicated **Security Auditor** and **Adversarial Critic** challenge risks, security, and over-engineering—reporting directly to you without suppression.
- **Enforces Gates, Approvals & Guardrails:** Progress advances through clear gates with your approval while hooks and file-scope tokens guard code edits and risky shell commands.
- **Keeps Memory on Disk & Exports Cleanly:** Specs, decisions, tasks, and history live on disk for instant crash recovery—and `/export` splits clean deployable app code (`release/`) from full portable governance memory so `/import` resumes seamlessly on any PC.

### Builder OS Is vs. Is Not
- ✅ **What it IS:** A zero-dependency PowerShell (`PowerShell 5.1+` / `pwsh 7+`) + Markdown + JSON operating system (`AGENTS.md`, `.agents/`, `scripts/`, `templates/`) built natively for **Google Antigravity** with a data-driven **Multi-Tool Adapter Layer** (`.agents/harness-plan.json` + `scripts/setup-harness.ps1`) supporting **Claude Code**, **Codex CLI**, **OpenClaw**, **Hermes**, and custom harnesses across **Windows, macOS, and Linux**.
- ❌ **What it IS NOT:** A hosted cloud dashboard, a Node/Python package dependency, or a "one-click magic prompt" that skips review.

> *"Hey there, it's BuilderOS — your human-governed AI Development Organization OS. How can I help you today?"*

---

## Why Prompt-Only AI Coding Fails (And How Builder OS Solves It)

| Problem | How Builder OS Stops It | Real Outcome |
| :--- | :--- | :--- |
| **Chat Amnesia & Crashes** | Stores project stage, locked specs, tasks, and activity across disk registers (`/status`). | Resume at the exact step after any reset or PC reboot. |
| **Silent Spec Drift** | Locks specifications with cryptographic hashes (`verify-hash.ps1`); changed specs revoke code access (`SECURITY LOCK (Gate 3)`). | Code stays aligned with what you actually approved. |
| **AI Overcoding (10–80 Line Bloat)** | **File-scope hooks** block stray files; **Lean Implementation (`Rule 10`)**, minimal TDD (`sdd-tdd`), **Debt Checks (`Rule 11`)**, and red-team review trim excess code. | Minimal, clean diffs instead of over-engineered wrappers. |
| **Unscoped Edits & Prompt Fatigue** | One time-bounded token per task authorizes declared implementation files cleanly (`grant-approval.ps1`). | Focused autonomy inside scope without constant nag prompts. |
| **Risky Terminal Commands** | Command hooks intercept destructive/external shell patterns across Windows & POSIX (`git push`, `rm -rf`, `rmdir /s`, `drop table`, etc.) with `force_ask`. | No accidental wipes or unapproved remote pushes. |
| **Blind Legacy Patching** | **Gate 0 (`/study`)** inspects non-native repos and blocks edits until Study Permission + onboarding finish. | Zero reckless patches on half-understood codebases. |
| **Multi-Project Contamination** | Isolates every project under `projects/<name>/` with its own `.git`, path guards, and `/switch` context lock. | Work on multiple initiatives without context bleeding. |
| **Portable Delivery & Re-Import** | `/export` separates clean runnable `release/` code from portable governance memory for `/import` on any machine. | Ship spotless production builds while carrying full history anywhere. |

---

## 📦 Dual-Output `/export` & Resume-Anywhere `/import`

Most AI tools trap your project's context inside one chat window—or dump internal prompt files into your deployable app folder. **`export-project.ps1` (`/export`) solves both in one step** by splitting every exported project into two clean sibling folders:

```text
<destination>/<project-name>/
├── release/               <- 1. Clean Deliverable: runnable app code & assets ONLY (zero OS/PRD/register/harness files)
├── <project-name>/        <- 2. Portable OS Memory: docs/, registers/, audit/, .agents/, AGENTS.md
├── export-manifest.json   <- Locked spec SHA-256 hashes, version, stage & task completion summary
└── README.md              <- Clear instructions for hosting release/ vs. re-importing into Builder OS
```

- 🚀 **Ready to Host (`release/`):** Deploy `release/` straight to production, CI/CD, or a client repo—with **zero** internal PRDs, registers, or generated tool setup files inside.
- 🧳 **Resume on Any OS / PC (`/import`):** Send `<destination>/<project-name>` to any Windows, macOS, or Linux machine, run `scripts/import-project.ps1`, and Builder OS restores code and governance memory, strips untrusted source hooks (`[GUARD]`), syncs fresh host OS rules, verifies every locked SHA-256 spec hash (`[VERIFIED]` or `[DRIFT]`), and resumes at the exact task where you stopped.

---

## 🛡️ Technical Architecture & Enforcement Pipeline

### 1. Deterministic `PreToolUse` & `PostToolUse` Hook Engine (`hooks.json`)

![Hook Enforcement Pipeline](assets/hook-enforcement-flow.svg)

```mermaid
flowchart LR
    Agent["AI Agent Tool Call<br/>(write_file | edit_file | run_command | read)"] --> Pre["PreToolUse Hook (15s)<br/>write_file | edit_file | run_command<br/>scripts/verify-approval.ps1"]
    Agent -->|"Read-only / unmatched tools (*)"| Post["PostToolUse Hook (10s, matcher: *)<br/>scripts/audit-action.ps1 -> audit/audit-log.jsonl"]
    Pre -->|"shell_exec (run_command / Bash)"| Gate4["Gate 4 Destructive Pattern Guard<br/>git push, npm publish, rm -rf, rmdir /s, drop table..."]
    Gate4 -->|"Destructive / External"| ForceAsk["force_ask<br/>(ask on 3-state tools)"]
    Gate4 -->|"Safe Command"| Allow["allow"]
    Pre -->|"Unknown / unmapped tool"| AskUnmapped["ask<br/>(Fail Closed)"]
    Pre -->|"Protected paths (.agents/, scripts/, registers/, AGENTS.md, CLAUDE.md)"| AskCtrl["ask<br/>(Control-Plane Guard)"]
    Pre -->|"docs/, drafts/, templates/, tests/"| Allow
    Pre -->|"projects/&lt;name&gt;/src/"| Token["Check registers/approval-register.json<br/>ACTIVE + Unexpired + allowedFiles"]
    Token -->|"Missing or Unscoped"| Ask["ask"]
    Token -->|"Token Found"| Hash["scripts/verify-hash.ps1<br/>LF-Normalized SHA-256"]
    Hash -->|"Hash Mismatch"| Deny["deny<br/>SECURITY LOCK (Gate 3)"]
    Hash -->|"Hash Verified"| Allow
    Allow -.->|"Executes"| Post
    Ask -.->|"If PO approves"| Post
    ForceAsk -.->|"If PO approves"| Post
```

### 2. Spec-to-Release Lifecycle & Workspace Isolation

![Lifecycle and Workspace Isolation](assets/lifecycle-and-isolation.svg)

Under the hood, each project stores **5 JSON registers** (`project-register.json`, `spec-register.json`, `decision-register.json`, `task-register.json`, `approval-register.json`), chronological UTF-8 `audit/audit-log.jsonl` events, and LF-normalized SHA-256 spec hashes (`verify-hash.ps1`). Full schemas and hook payloads live in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

### 3. Multi-Tool Auto-Detect & Declarative Data Plan (`v2.0.0`)

Rather than duplicating governance logic per tool, [.agents/harness-plan.json](.agents/harness-plan.json) + [scripts/setup-harness.ps1](scripts/setup-harness.ps1) detect active tools in your workspace/environment and generate thin native setup files on demand—with **honest capability reporting** (`native-pre-post` vs. `cli-bridge` vs. `rule-only`):

| Harness | Enforcement Mode | Auto-Generated Setup Targets | Real Guardrail Capability |
| :--- | :---: | :--- | :--- |
| `antigravity` | `native-pre-post` | `AGENTS.md` + `.agents/hooks.json` | Deterministic `PreToolUse` block/ask/deny + `PostToolUse` audit |
| `claude-code` | `native-pre-post` | `CLAUDE.md` + `.claude/commands/builder-os.md` + `.claude/settings.json` | Deterministic `PreToolUse`/`PostToolUse` hooks (`Bash`, `Write`, `Edit`, `MultiEdit`, `NotebookEdit`; `force_ask` → `ask`) |
| `codex` | `cli-bridge` | `AGENTS.md` + `.codex/builder-os-bridge.json` | Shared rules + CLI bridge manifest (`verify-approval.ps1` when invoked; no native editor hook blocking) |
| `openclaw` | `rule-only` | `.openclaw/BUILDER_OS_RULES.md` | Advisory rules + explicit OS script invocation (`PreToolUse` blocking not native) |
| `hermes` | `rule-only` | `.hermes/BUILDER_OS_RULES.md` | Advisory rules + explicit OS script invocation (`PreToolUse` blocking not native) |
| `custom` | `rule-only` | `.<tool>/BUILDER_OS_RULES.md` | Fail-closed starter template (`toolMap` empty by default; zero auto-granted permissions) |

- **Cross-OS Hook Execution:** On macOS/Linux/POSIX shells, [.agents/hooks.json](.agents/hooks.json) and generated `.claude/settings.json` resolve `pwsh` via [scripts/invoke-hook.sh](scripts/invoke-hook.sh) (`#!/bin/sh`, strict `LF`) and fail closed cleanly (`ask` JSON) if `pwsh` is missing; on Windows, they resolve `pwsh` with `powershell.exe` fallback. Override target hook format explicitly anytime with `-TargetOS auto|windows|posix` or register future tools with `-Tool custom -CustomName <name>`.

---

## ⚖️ Candid Trade-Offs & Honest Enforcement Boundaries

Builder OS prioritizes **predictability over speed-at-all-costs**. Five intentional checkpoints add 2–5 minutes upfront to prevent hours of downstream rework:

1. **Multi-Round Discovery (`Core Rule 14`):** Refuses to lock `01-prd.md` after a single vague prompt—runs follow-up clarity rounds until edge cases and `NG-*` Non-Goals are explicit.
2. **Upfront GitHub Remote Gate (`Core Rule 13`):** Checks `git remote get-url origin` during `/new` and pushes you to connect an empty repo before Gate 1 for immutable history and crash protection.
3. **Explicit Task Tokens (`grant-approval.ps1`):** Holds `projects/<name>/src/` writes until an unexpired token lists exact `allowedFiles` bound to the spec hash.
4. **Strict Red-Green-Refactor (`sdd-tdd`):** Requires a failing test in `tests/` before minimal implementation in `src/`.
5. **Gate 0 Legacy Refusal (`/study`):** Refuses quick patches on unstudied external codebases until Study Permission and `-Bootstrap` complete.

### Script-Enforced vs. Agent-Rule-Enforced Boundaries (Zero Overclaiming)
- 🔒 **PowerShell Hook / Script Enforcement (`scripts/` + `.agents/hooks.json` + `.agents/harness-plan.json`):**
  - `verify-approval.ps1` (`PreToolUse` / canonical bridge via `harness-lib.ps1`): normalizes Antigravity, Claude Code (`Write`/`Edit`/`MultiEdit`/`Bash`), and canonical payloads; gates `projects/<name>/src/` writes via active token + `allowedFiles` + LF-normalized SHA-256 (`allow` / `ask` / `deny` `SECURITY LOCK (Gate 3)`); **protects control-plane paths** (`.agents/`, `.claude/`, `.codex/`, `.openclaw/`, `.hermes/`, `scripts/`, `registers/`, `AGENTS.md`, `CLAUDE.md`, and out-of-workspace targets → `ask`); **fails closed (`ask`) on unknown/unmapped mutating tools or corrupt plan files**; and escalates destructive/external shell patterns across Windows & POSIX (`git push`, `npm publish`, `rmdir /s`, `rm -rf`, `mkfs.`, `dd if=...of=/dev/`, `drop table`, etc. → `force_ask`, mapped to `ask` on 3-state tools). `grant-approval.ps1`'s `allowedCommands` remains advisory metadata, and Gate 3 `deny` checks dynamically without mutating `approval-register.json`.
  - `audit-action.ps1` (`PostToolUse` `*`): normalizes multi-harness tool payloads and appends every invocation to `audit/audit-log.jsonl`.
  - `new-project.ps1`, `status-project.ps1`, `export-project.ps1`, `import-project.ps1`, `study-project.ps1`, `delete-project.ps1`: enforce `^[a-zA-Z0-9_\-]+$` containment, GitHub `origin` checks, zero-OS-clutter `release/` exports across all generated harness files, and untrusted source hook stripping on `/import` + `/study`.
- 📋 **Agent-Rule / Skill / Independent-Review Enforcement (`AGENTS.md` + `.agents/`):**
  - **In-file overcoding & bloat prevention** (1-line fix vs. 10–80 extra lines inside an allowed file): enforced by **Rule 10 (`Lean Implementation`)**, **Rule 11 (`Post-Task Debt Check`)**, **`sdd-tdd`** (*simplest code to pass*), and **`sdd-adversarial-review`** (*Over-Engineering check*)—hooks govern *which* files change, not diff line count.
  - **Independent Review (`security-auditor` & `adversarial-critic`):** Triggered by workflow rules at Gate 1 (`sdd-prd`), Gate 2 (`sdd-architecture`), and Stage 12 (`sdd-adversarial-review` -> `audit/critique-[stage]-[date].md`), rather than `.ps1` hooks.
  - **Post-Gate Milestone Checkpoints (`Rule 13`):** Commits/pushes after Gate 1, Gate 2, Gate 3 TDD tasks, and `DELTA-*` updates are agent-orchestrated under Rule 13 + `.agents/workflows/help.md` (with `git push` still requiring PO Gate 4 approval).

---

## 🚦 Six Governance Gates & Role-Separated Team

### Governance Gates (`0`–`5`)

| Gate | Stage | Enforcement Mechanism |
| :--- | :--- | :--- |
| **Gate 0** | Study Permission | `study-project.ps1` classifies non-native codebases (`EXTERNAL_OR_INCOMPLETE`) and blocks edits until PO Study Permission. |
| **Gate 1** | PRD & Requirements | Enforces Rule 14 clarity rounds + `adversarial-critic` review, then locks `docs/01-prd.md` SHA-256 in `registers/spec-register.json`. |
| **Gate 2** | Architecture & ADRs | Designs `docs/02-architecture.md` + `docs/adr/`, passes `security-auditor` review, and locks architecture SHA-256. |
| **Gate 3** | Scoped Tokens, TDD & Drift | `verify-approval.ps1` enforces `allowedFiles` + spec SHA-256 parity; mid-build scope edits require `docs/deltas/` (`DELTA-*`) re-approval. |
| **Gate 4** | Shell Guard & Post-Task Audit | Escalates destructive/external `run_command` patterns (`force_ask`) and runs tests + Rule 11 debt checks before closing tasks. |
| **Gate 5** | Export & Release | `export-project.ps1` outputs separated `release/` code + `<project>/` governance memory + `export-manifest.json`. |

### Role-Separated Agents ([.agents/subagents/](.agents/subagents))

| Role | Permission | Responsibility & Guardrails |
| :--- | :---: | :--- |
| `chief-ai` | `PROPOSE` | Coordinates lifecycle, enforces Greeting + Remote Gate + Rule 14; cannot self-approve. |
| `product-lead` | `PROPOSE` | Runs Dual-Layer discovery (`sdd-clarify`) & writes Gherkin PRDs (`sdd-prd`) in `docs/drafts/`; cannot code. |
| `chief-architect` | `PROPOSE` | Designs blueprints & ADRs (`sdd-architecture`); cannot alter baseline PRD or write `src/`. |
| `tech-lead` | `EXECUTE` | Implements via strict Red-Green-Refactor (`sdd-tdd`); restricted to active token's `allowedFiles`. |
| `adversarial-critic` | `PROPOSE` | Red-teams PRDs, architecture & code (`sdd-adversarial-review`); immune to suppression, reports to PO. |
| `security-auditor` | `PROPOSE` | Audits SHA-256 hashes, audit logs & zero-secrets boundaries; read-only authority reporting to PO. |

Specialist templates in [.agents/subagent-templates/](.agents/subagent-templates): `database-architect`, `devops-engineer`, `penetration-tester`. Independent reviews run at Gate 1 (`sdd-prd`), Gate 2 (`sdd-architecture`), and post-task review (`sdd-adversarial-review`), saving unedited findings to `audit/critique-[stage]-[date].md`.

---

## 🛠️ Operational Commands & Scripts

| Command | Script | What It Does |
| :--- | :--- | :--- |
| `/new` | `scripts/new-project.ps1` | Scaffolds `projects/<name>/`, initializes `.git` (`main`), switches active context, checks GitHub remote (`-RepoUrl`, `-SkipGitHubPrompt`). |
| `/status` | `scripts/status-project.ps1` | Reconstructs live stage, `GitHubRemote` status, spec hashes, task counts, active tokens, and next step (`-All`, `-Json`). |
| `/switch` | `scripts/switch-project.ps1` | Atomically updates `.agents/active-context.json` to keep multi-project sessions isolated. |
| `/study` | `scripts/study-project.ps1` | Classifies `NATIVE_OS` vs. `EXTERNAL_OR_INCOMPLETE`, enforces Gate 0, warns `[UNTRUSTED_HOOKS_IGNORED]` on external hooks, and supports `-Bootstrap`. |
| `/export` | `scripts/export-project.ps1` | Splits clean `release/` build (stripping OS & harness artifacts) from `<project>/` governance memory + `export-manifest.json`. |
| `/import` | `scripts/import-project.ps1` | Restores exported bundle anywhere, strips untrusted source hooks (`[GUARD]`), syncs host OS rules, and flags `[DRIFT]` if any spec hash changed. |
| `/delete` | `scripts/delete-project.ps1` | Validates path containment, shows size summary, requires `YES`, clears read-only `.git` locks, and audits deletion. |
| `/help` | `.agents/workflows/help.md` | Prints all commands, Gates `0`–`5`, `DELTA-*`, Rule 13 checkpointing, and Rule 14 rules. |
| — | `scripts/setup-harness.ps1` | Auto-detects tools via `.agents/harness-plan.json` and generates per-tool setup files (`-DetectOnly`, `-Tool`, `-TargetOS`, `-CustomName`). |
| — | `scripts/harness-lib.ps1` | Shared data-plan loader, PowerShell runtime resolver (`pwsh`/`powershell.exe`), tool mapper, path guard & event normalizer. |
| — | `scripts/invoke-hook.sh` | Lightweight POSIX hook launcher (`#!/bin/sh`) resolving `pwsh` or failing closed (`ask` JSON) when missing. |
| — | `scripts/verify-hash.ps1` | Computes deterministic `LF`-normalized UTF-8 SHA-256 digests. |
| — | `scripts/grant-approval.ps1` | Issues atomic time-bounded execution tokens bound to spec SHA-256 + target files. |

---

## Quick Start

### Prerequisites
- **Windows 10 / 11:** **PowerShell 5.1+** (built-in) or **PowerShell 7+ (`pwsh`)** & **Git**
- **macOS / Linux:** **PowerShell 7+ (`pwsh`)** & **Git** (if `pwsh` is missing on POSIX, `scripts/invoke-hook.sh` safely fails closed with `ask` JSON)

### 1. Clone & Run Isolated Self-Tests
Both suites run with zero leftover artifacts (`test-workflows.ps1` runs `17 / 17` checks, including auto-detection, multi-tool setup generation, clean `export`/`import`, `<1s` read-only doc link/anchor, SVG XML, and hygiene checks in `TEST 15` — use `pwsh` on macOS/Linux/PS7+ or `powershell` on Windows PS 5.1):

```powershell
git clone https://github.com/Gangstar997/Builder-OS.git
cd Builder-OS

# Windows PowerShell 5.1+:
powershell -NoProfile -ExecutionPolicy Bypass -File ./scripts/test-governance.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File ./scripts/test-workflows.ps1

# macOS / Linux / PowerShell 7+ (pwsh):
pwsh -NoProfile -File ./scripts/test-governance.ps1
pwsh -NoProfile -File ./scripts/test-workflows.ps1
```

### 2. Start an Isolated Project
```powershell
pwsh -NoProfile -File ./scripts/new-project.ps1 -Name "payments-api"
# (On Windows PS 5.1 use: powershell -NoProfile -ExecutionPolicy Bypass -File ./scripts/new-project.ps1 ...)
# Non-interactive options: -RepoUrl "https://github.com/<user>/payments-api.git" or -SkipGitHubPrompt
```

### 3. Lock Specs & Issue a Scoped Task Token
```powershell
pwsh -NoProfile -File ./scripts/verify-hash.ps1 -FilePath "./projects/payments-api/docs/02-architecture.md"

pwsh -NoProfile -File ./scripts/grant-approval.ps1 `
  -Project "payments-api" `
  -TaskId "TASK-001" `
  -SpecFile "docs/02-architecture.md" `
  -Files "src/ledger.ts","tests/ledger.test.ts"
```

### 4. Auto-Detect Tools, Recover State, Export Clean Code, or Resume Anywhere
```powershell
# Detect installed AI coding tools and generate matching setup files from .agents/harness-plan.json
pwsh -NoProfile -File ./scripts/setup-harness.ps1 -DetectOnly
pwsh -NoProfile -File ./scripts/setup-harness.ps1 -Tool claude-code -TargetOS auto

# Reconstruct exact project state after a crash or new session
pwsh -NoProfile -File ./scripts/status-project.ps1 -Name "payments-api"

# Export separated release/ deliverable + portable governance bundle
pwsh -NoProfile -File ./scripts/export-project.ps1 -Name "payments-api" -Destination "./exports"

# Resume on any Windows, macOS, or Linux machine with full spec verification & synced host rules
pwsh -NoProfile -File ./scripts/import-project.ps1 -Source "./exports/payments-api"
```

### Verified CLI Outputs (Real Test Captures)

<details>
<summary><strong>1. Hook Enforcement & Tamper-Lock Suite (<code>scripts/test-governance.ps1</code>)</strong></summary>

```text
=== TEST 1: verify-hash.ps1 ===
Computed Hash: 29838e64336f7545163f72034e0597c967d373900f308e5449c83c5c0d350629
TEST 1 PASSED: Valid 64-char SHA-256 hash

=== TEST 3: grant-approval.ps1 ===
TASK APPROVAL TOKEN ISSUED SUCCESSFULLY
Approval ID   : APP-TASK-001-20261202-060149
Project       : _test_gov_sandbox
Task ID       : TASK-001
Spec Bound    : docs\01-prd.md (29838e64336f7545163f72034e0597c967d373900f308e5449c83c5c0d350629)
Allowed Files : src\app.ts
TEST 3 PASSED: Approval token issued and verified in register

=== TEST 4: verify-approval.ps1 Hook Scenarios ===
Scenario 4A [Drafting]: Decision = allow (Expected: allow)
Scenario 4B [Authorized src/app.ts]: Decision = allow (Expected: allow)
Scenario 4C [Unauthorized src/other.ts]: Decision = ask (Expected: ask)
Scenario 4D [Destructive command]: Decision = force_ask (Expected: force_ask)
Scenario 4E [Tampered Specification]: Decision = deny (Expected: deny)
Scenario 4E Reason: SECURITY LOCK (Gate 3): Approved specification 'docs\01-prd.md' has been altered (Hash mismatch). All active task approvals are revoked until reviewed by the Project Owner.

=== ALL EMPIRICAL GOVERNANCE TESTS EXECUTED AND PASSED (ZERO RESIDUE) ===
```

</details>

<details>
<summary><strong>2. Crash Recovery & Remote Gate Report (<code>scripts/status-project.ps1</code>)</strong></summary>

```text
==========================================================
PROJECT STATE RECONSTRUCTION REPORT: _demo_capture
==========================================================
Project Name        : _demo_capture
Location            : <workspace>\projects\_demo_capture
Lifecycle Stage     : IDEA
Version             : 1.0.0
Owner               : ProjectOwner
GitHub Remote       : NOT_CONNECTED
ADRs Registered     : 0
Tasks Progress      : 0 / 0 completed
Active Token Scopes : 0 active

--- GITHUB REMOTE CONNECTION GATE ---
  Connect an empty GitHub repo (git remote add origin <url>) before Gate 1 for:
    1. Immutable Version History (locked PRD/Architecture hashes, DELTA changes, TDD milestones)
    2. Disaster & Crash Protection (zero loss of code, registers, or audit trails)

--- SPECIFICATION HASH INTEGRITY ---
SpecFile                Status         ExpectedHash ActualHash
--------                ------         ------------ ----------
docs/01-prd.md          DRAFT_UNLOCKED NOT_LOCKED   29838e64336f7545...
docs/02-architecture.md DRAFT_UNLOCKED NOT_LOCKED   a41ceac582c44b8c...

--- RECOVERY & NEXT RECOMMENDED STEP ---
  GitHub Remote Gate (NOT_CONNECTED): Connect an empty GitHub repository (origin) before Gate 1 PRD locking for immutable history & crash protection, then complete Stage 1 (PRD Drafting).
==========================================================
```

</details>

<details>
<summary><strong>3. Workflow, Export/Import & Multi-Tool Suite (<code>scripts/test-workflows.ps1</code> — 17 / 17 PASSED)</strong></summary>

```text
TEST 1 PASSED: Successfully auto-detected fixture project and exported to <temp>\_test_wf_fixture
TEST 2 PASSED: Separated export structure verified (clean release/, OS _test_wf_fixture/, README.md, manifest)
TEST 3 PASSED: Export destination inside source directory correctly rejected
TEST 4 PASSED: Path traversal attack vectors safely rejected
TEST 5 PASSED: Project '_test_wf_dummy' created and cleanly deleted
TEST 6 PASSED: Invalid source folder lacking docs/registers correctly rejected
TEST 7 PASSED: Full roundtrip import verified (governance memory restored, rules synced, cleaned)
TEST 8 PASSED: Native OS project classified accurately with verified specs and zero drift
TEST 9 PASSED: Gate 0 enforced, template verified, OS skeleton bootstrapped with zero source overwrite
TEST 10 PASSED: Specification tampering detected and flagged as [DRIFT] immediately on import
TEST 11 PASSED: Unconfirmed import safely aborted; existing project completely protected
TEST 12 PASSED: All 5 operational actions (EXPORT, IMPORT, DELETE, STUDY, BOOTSTRAP) verified in audit log
TEST 13 PASSED: State reconstructed accurately from disk (stage, tasks, specs, guidance)
TEST 14 PASSED: Context switching, invalid rejection, and active project tracking verified
TEST 15 PASSED: Doc links/anchors, SVG XML, and zero personal/third-party hygiene verified
TEST 16 PASSED: Auto-detect, data-plan generation, custom fallback, POSIX shim, and honest modes verified
TEST 17 PASSED: Multi-tool artifacts stripped from release/ and untrusted source hooks isolated on /import & /study
--- Executing Guaranteed Zero-Residue Cleanup ---
Zero-residue verification confirmed: No test directories remain in projects/.
WORKFLOW TEST SUMMARY: 17 / 17 TESTS PASSED
```

</details>

---

## 📂 Repository Structure

```text
Builder-OS/
├── AGENTS.md                       # Core Operating Rules 1-14 & slash-command registry
├── .gitattributes                  # Deterministic LF line-ending rules across Windows/macOS/Linux
├── README.md                       # Overview, workflows, architecture & quick start
├── CHANGELOG.md                    # Release history (v1.0.0 – v2.0.0)
├── CONTRIBUTING.md                 # Contribution standards & self-test checklist
├── LICENSE                         # MIT License (Babu Singh, 2026)
├── .github/                        # Issue & Pull Request templates
├── assets/                         # Brand banner, square icon & vector diagrams
├── docs/
│   └── ARCHITECTURE.md             # Deep-dive hook payloads, schemas & protocols
├── .agents/
│   ├── active-context.json         # Active project pointer
│   ├── harness-plan.json           # Declarative multi-tool data plan & capability map
│   ├── hooks.json                  # PreToolUse & PostToolUse configuration
│   ├── rules/                      # Constitution, governance gates & security baseline
│   ├── skills/                     # 6 native SDD skills
│   ├── subagents/                  # 6 active role definitions
│   ├── subagent-templates/         # 3 specialist role blueprints
│   └── workflows/                  # /delete, /export, /help, /import, /status, /study
├── scripts/                        # 16 PowerShell scripts + POSIX hook shim (invoke-hook.sh)
├── templates/standard-project/     # Clean project scaffold with 5 JSON registers
└── projects/                       # Isolated per-initiative workspaces (.gitkeep tracked)
```

---

## 📜 Core Operating Rules (1–14)

Enforced across all agents via [AGENTS.md](AGENTS.md):
1. **Human Authority** — Project Owner holds sole sign-off on destructive, architectural, and release actions.
2. **Lean Role Operation** — Agents operate strictly within assigned role boundaries.
3. **Spec-Driven Development** — No `src/` code without an approved PRD, Architecture, and active approval token.
4. **Independent Audit Immunity** — Adversarial Critic & Security Auditor findings cannot be edited or suppressed.
5. **Path & Environment Discipline** — Projects live isolated inside `projects/<name>/`.
6. **Study Gate on External Code** — Zero edits on external/incomplete code without explicit PO Study Permission.
7. **Multi-Project Isolation & Disambiguation** — Never guess target projects; honor `.agents/active-context.json`.
8. **Same-Chat Project Switch Protocol** — Recommend starting a fresh chat on project switch unless explicitly confirmed + `/switch`.
9. **Crash & State Reconstruction** — Always reconstruct state from on-disk registers via `/status`.
10. **Lean Implementation** — Prefer built-in standard capabilities over wrappers or bloated dependencies.
11. **Post-Task Review & Debt Check** — Verify passing tests and audit touched files for dead code or hacks before closing tasks.
12. **Onboarding Greeting Rule** — Greet new sessions and ideas as BuilderOS, introduce guardrails, and invite input.
13. **Mandatory GitHub Remote & Automated Gate-Sync Rule** — Verify `origin` at `/new` and before Gate 1; each project maintains isolated `.git` under `projects/<name>/`, auto-committing & pushing Gate 1, Gate 2, Gate 3 TDD tasks, and `DELTA-*` updates (queueing locally if offline), followed by a read-only sanity check (`git status -sb`, `git ls-remote origin`, `test-workflows.ps1`) reporting findings directly with no auto-edit/push loops.
14. **Dual-Layer, Dynamic-Option & Iterative-Clarity Discovery Rule** — Frame questions in plain language + `[Tech: ...]`, provide unbounded `N` `[ ] 1.`..`[ ] N.` choices (`[Single-Select]`/`[Multi-Select]` + `[ ] Custom: ...` + Quick-Reply Template), run iterative clarity rounds until edge cases and `NG-*` Non-Goals reach 100% clarity before spec lock, and deliver candid Proactive Partner Advisory.

---

## 🚀 GitHub Launch Checklist & 🤝 Contributing

- **About Description:** `Zero-dependency, human-governed AI software engineering OS with PreToolUse hooks, SHA-256 spec locks, scoped approval tokens, and portable project memory.`
- **Topics:** `ai-agents`, `spec-driven-development`, `tdd`, `governance`, `powershell`, `human-in-the-loop`, `developer-tools`, `agentic-workflows`
- **Social Preview Image:** Upload [assets/builder-os-banner.png](assets/builder-os-banner.png) (`1024×512`, exact `2:1`) in **Settings → General → Social preview** (optional `1:1` avatar/org mark: [assets/builder-os-icon.png](assets/builder-os-icon.png), `500×500`).
- **Contributions:** PRs preserving zero external dependencies, cross-OS PowerShell (`PowerShell 5.1+` / `pwsh 7+`) compatibility, and `17 / 17` test hygiene are welcome—see [CONTRIBUTING.md](CONTRIBUTING.md) and [.github/](.github).

---

## Author & License

Designed and authored by **Babu Singh**.  
Released under the [MIT License](LICENSE).
