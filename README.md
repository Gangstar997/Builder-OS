<div align="center">

![Builder OS — Hook-Enforced Governance & SHA-256 Locks for AI Coding](assets/builder-os-banner.png)

# Builder OS

**File-system & hook-enforced governance for AI software engineering.**

*Zero external dependencies. LF-normalized SHA-256 spec locks. Scoped execution tokens. Crash-recoverable on-disk registers.*

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Platform: Windows PowerShell 5.1+](https://img.shields.io/badge/Platform-Windows%20PowerShell%205.1%2B-012456.svg)](#quick-start)
[![Dependencies: Zero](https://img.shields.io/badge/Dependencies-Zero-brightgreen.svg)](#why-prompt-only-ai-coding-fails-and-how-builder-os-solves-it)
[![Author: Babu Singh](https://img.shields.io/badge/Author-Babu%20Singh-black.svg)](#author--license)

</div>

---

## What Is Builder OS? (30-Second Overview)

**Builder OS** is a zero-dependency Windows PowerShell + JSON governance engine and agent operating system created by **Babu Singh** for **Google Antigravity** workspaces.

Instead of *hoping* an AI coding assistant remembers your requirements, avoids unapproved edits, or writes tests before shipping code, Builder OS moves those rules **out of fragile chat prompts and onto disk**:

- **For Non-Technical Founders & Solo Builders:** Every discovery question pairs a jargon-free plain-language explanation with technical precision (`[Tech: ...]`), asks unlimited dynamic choices (`[ ] 1.`..`[ ] N.` + Custom input), flags contradictory or risky decisions honestly, and protects your work via mandatory upfront GitHub backups.
- **For Software Engineers & Tech Leads:** Approved PRDs and architectures are **SHA-256 locked**, every write to `src/` is gated by a **`PreToolUse` PowerShell hook** checking an active file-scoped token, destructive shell commands escalate to **`force_ask`**, and every tool execution logs to an append-only JSONL audit trail.

On first run, Builder OS greets the Project Owner directly:
> *"Hey there, it's BuilderOS — your human-governed AI Development Organization OS. How can I help you today?"*

---

## Why Prompt-Only AI Coding Fails (And How Builder OS Solves It)

| Failure Mode in Prompt-Only AI Coding | Why Prompt Rules Fail | How Builder OS Enforces It on Disk |
| :--- | :--- | :--- |
| **Silent Spec Drift** | Models forget early constraints and quietly alter architecture mid-build. | `verify-hash.ps1` locks LF-normalized SHA-256 digests of `01-prd.md` & `02-architecture.md` in `registers/spec-register.json`. Any mismatch triggers **`deny` (`SECURITY LOCK (Gate 3)`)**. |
| **Scope Creep & Drive-By Edits** | Unrestricted write tools let agents touch unrelated files across `src/`. | `verify-approval.ps1` checks `registers/approval-register.json`. Writes to `projects/<name>/src/` without an unexpired token matching `allowedFiles` escalate to **`ask`**. |
| **Approval Fatigue** | Asking permission on every single file edit slows real work to a crawl. | Once the Project Owner runs `grant-approval.ps1` for a task, writes to declared files and drafting in `docs/` & `tests/` pass autonomously (`allow`). |
| **Session-Crash Amnesia** | A cleared chat or terminal crash wipes context of what was built or locked. | All state lives across **5 JSON registers** + `audit/audit-log.jsonl`. Running `/status` (`status-project.ps1`) reconstructs exact stage, hashes, tasks, and next step. |
| **Blind Legacy Patching** | Agents immediately edit half-understood imported repos and break invariants. | **Gate 0 (`/study`)** classifies non-native codebases as `EXTERNAL_OR_INCOMPLETE` and blocks edits until Study Permission + optional `-Bootstrap`. |
| **Dangerous Shell Execution** | One bad terminal command can wipe folders or push broken commits. | `verify-approval.ps1` inspects every `run_command` and escalates `git push`, `npm publish`, `rmdir /s`, `Remove-Item ... -Recurse -Force`, `drop table/database`, `format`, and `net user` to **`force_ask`**. |
| **Multi-Project Contamination** | Keeping multiple initiatives in one workspace causes cross-project bleed. | Projects run inside isolated `projects/<name>/` directories (each with its own `.git`), canonical path-traversal guards, and atomic `.agents/active-context.json`. |
| **Half-Baked Requirements** | Single-shot prompts lock vague specs before edge cases or non-goals are surfaced. | **Core Rule 14** enforces multi-round iterative discovery, dynamic options, `NG-*` Non-Goals, and candid partner pushback before `01-prd.md` can lock. |

---

## Architecture & Enforcement Pipeline

### 1. Deterministic `PreToolUse` & `PostToolUse` Hook Engine

![Hook Enforcement Pipeline](assets/hook-enforcement-flow.svg)

```mermaid
flowchart LR
    Agent["AI Agent Tool Call<br/>(write_file | edit_file | run_command | read)"] --> Pre["PreToolUse Hook (15s)<br/>write_file | edit_file | run_command<br/>scripts/verify-approval.ps1"]
    Agent -->|"Read-only / unmatched tools (*)"| Post["PostToolUse Hook (10s, matcher: *)<br/>scripts/audit-action.ps1 -> audit/audit-log.jsonl"]
    Pre -->|"run_command"| Gate4["Gate 4 Destructive Pattern Guard<br/>git push, npm publish, rmdir /s, drop table..."]
    Gate4 -->|"Destructive / External"| ForceAsk["force_ask<br/>(PO Escalation)"]
    Gate4 -->|"Safe Command"| Allow["allow"]
    Pre -->|"docs/, drafts/, tests/, .agents/"| Allow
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

For full JSON schemas, token format, canonical path validation, and script vs. rule enforcement boundaries, read [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

---

## Candid Trade-Offs: Where Builder OS Can Feel Hectic (And Why It's Worth It)

Builder OS does **not** optimize for "one prompt -> 10 unreviewed files in 15 seconds." Deliberate checkpoints add 2–5 minutes upfront so you avoid hours of silent breakage later:

| Deliberate Friction Point | What Happens in Prompt-Only Tools | What Builder OS Forces Instead | Real Rework Avoided |
| :--- | :--- | :--- | :--- |
| **1. Multi-Round Brainstorming (`Core Rule 14`)** | AI guesses unspoken edge cases, picks a stack silently, and writes half-wrong features. | Runs follow-up rounds with plain + `[Tech: ...]` options, `NG-*` Non-Goals, and candid pushback before Gate 1 lock. | **Prevents building the wrong product** and catches contradictions *before* a single source file exists. |
| **2. Upfront GitHub Remote (`Core Rule 13`)** | Code stays local without versioned spec milestones; a bad refactor or PC crash loses days of context. | Prompts for an empty GitHub repo at `/new` and tracks `CONNECTED` vs `NOT_CONNECTED` in `/status`. | **Guarantees immutable recovery** of every locked PRD hash, `DELTA-*` shift, and passing TDD milestone. |
| **3. Scoped Task Approval Tokens (`grant-approval.ps1`)** | Agent edits 8 files across `src/` when you only asked to change 1 function. | `verify-approval.ps1` holds `src/` writes until an unexpired token lists exact `allowedFiles` bound to the spec hash. | **Eliminates drive-by edits**—and once scoped, approved edits + tests run autonomously without prompt fatigue. |
| **4. Strict Red-Green-Refactor (`sdd-tdd`)** | AI writes `src/` implementation first, then skips tests or writes shallow happy-path mocks. | Requires a failing test in `tests/` first, followed by lean `src/` code and post-task debt checks. | **Stops "compiled once" illusions** and leaves clean regression coverage on every feature. |
| **5. Gate 0 Refusal on Legacy Repos (`/study`)** | Agent immediately patches a symptom in an unstudied codebase, breaking hidden invariants elsewhere. | Refuses edits until Study Permission, `study-project.ps1` structural inspection, and `-Bootstrap` complete. | **Prevents cascading regressions** in imported or half-built projects. |

### Honest Scope & Script-vs-Rule Enforcement Boundaries
- **Is:** A zero-dependency Windows PowerShell 5.1+ / `.NET SHA256` governance OS built natively for Antigravity workspaces (`AGENTS.md`, `.agents/hooks.json`, `skills/`, `subagents/`, `workflows/`).
- **Isn't:** A hosted SaaS dashboard, a Node/Python package dependency, or a Linux/macOS bash suite (cross-platform PowerShell Core support is welcome via contributions).
- **Script-Enforced vs. Agent-Rule-Enforced Today:**
  - `verify-approval.ps1` deterministically gates `projects/<name>/src/` writes (active token + LF SHA-256 check) and escalates the 8 destructive/external `run_command` patterns (`force_ask`). Other project files (e.g., `registers/*.json`, `package.json`) and safe commands currently default to `allow`; `grant-approval.ps1`'s `allowedCommands` field is advisory token metadata.
  - `new-project.ps1` and `status-project.ps1` inspect and enforce the startup `origin` remote check in PowerShell (`CONNECTED:` vs. `NOT_CONNECTED`); subsequent Gate 1, Gate 2, Gate 3 TDD, and `DELTA-*` milestone git commits/pushes are orchestrated by the agent under **Rule 13** (with `git push` still requiring PO Gate 4 approval).

---

## Six Hard Governance Gates & Role Separation

### Governance Gates (`0`–`5`)

| Gate | Name | Enforcement Mechanism |
| :--- | :--- | :--- |
| **Gate 0** | Study Permission on External / Incomplete Code | `study-project.ps1` classifies unknown repos as `EXTERNAL_OR_INCOMPLETE`; agents refuse edits without PO Study Permission. |
| **Gate 1** | PRD & Requirements Sign-Off | Enforces Core Rule 14 clarity rounds, then locks LF-normalized SHA-256 of `docs/01-prd.md` in `registers/spec-register.json`. |
| **Gate 2** | System Architecture & ADR Sign-Off | Authors `docs/02-architecture.md` + `docs/adr/`, passes independent audit, and locks architecture SHA-256 hash. |
| **Gate 3** | Scoped Tokens, Strict TDD & Drift Lock | `verify-approval.ps1` enforces `allowedFiles` + SHA-256 parity; mid-build changes require formal `docs/deltas/` (`DELTA-*`) re-approval. |
| **Gate 4** | Destructive Shell Guard & Post-Task Audit | Intercepts destructive/outbound `run_command` patterns (`force_ask`) and audits tests + dead code before closing tasks. |
| **Gate 5** | Export & Release Sign-Off | `export-project.ps1` separates clean runnable `release/` code from `<project>/` governance memory + `export-manifest.json`. |

### Role-Separated AI Organization ([.agents/subagents/](.agents/subagents))

| Role | Permission | Boundary & Duty |
| :--- | :--- | :--- |
| `chief-ai` | `PROPOSE` | Coordinates lifecycle stages, enforces Greeting + Remote Gate + Rule 14; cannot approve its own proposals. |
| `product-lead` | `PROPOSE` | Runs Dual-Layer discovery (`sdd-clarify`) and writes Gherkin PRDs (`sdd-prd`) in `docs/drafts/`; cannot write code. |
| `chief-architect` | `PROPOSE` | Designs blueprints & ADRs (`sdd-architecture`); cannot modify the PRD or write `src/`. |
| `tech-lead` | `EXECUTE` | Implements via strict Red-Green-Refactor (`sdd-tdd`); restricted to active token's `allowedFiles`. |
| `adversarial-critic` | `PROPOSE` | Red-teams PRDs, architectures, and code (`sdd-adversarial-review`); immune to censorship, reports to PO. |
| `security-auditor` | `PROPOSE` | Verifies SHA-256 hashes, audit trails, and zero-secrets policy; read-only authority reporting to PO. |

Specialist templates included in [.agents/subagent-templates/](.agents/subagent-templates): `database-architect`, `devops-engineer`, and `penetration-tester`.

---

## Operational Commands & Governance Scripts

| Slash Command | Backing Script | Capability |
| :--- | :--- | :--- |
| `/new` | `scripts/new-project.ps1` | Scaffolds isolated `projects/<name>/`, initializes `.git` on `main`, switches active context, and checks GitHub remote (`-RepoUrl`, `-SkipGitHubPrompt`). |
| `/status` | `scripts/status-project.ps1` | Reconstructs live state, `GitHubRemote` status, spec hash integrity, task progress, active tokens, and next step (`-All`, `-Json`). |
| `/switch` | `scripts/switch-project.ps1` | Atomically updates `.agents/active-context.json` to isolate multi-project sessions. |
| `/study` | `scripts/study-project.ps1` | Classifies native vs. external repos, enforces Gate 0, and supports `-Bootstrap` without overwriting source code. |
| `/export` | `scripts/export-project.ps1` | Outputs separated `release/` deliverable code + `<project>/` governance memory + `export-manifest.json`. |
| `/import` | `scripts/import-project.ps1` | Restores an export bundle, syncs host OS rules, and verifies SHA-256 integrity (`[DRIFT]` alert on mismatch). |
| `/delete` | `scripts/delete-project.ps1` | Enforces canonical containment, prints file/size summary, requires `YES`, clears read-only `.git` objects, and logs deletion. |
| `/help` | `.agents/workflows/help.md` | Renders complete command syntax, Gates `0`–`5`, `DELTA-*`, automated git sync rules, and Rule 14 discovery rules. |
| — | `scripts/verify-hash.ps1` | Computes deterministic `LF`-normalized UTF-8 SHA-256 digests. |
| — | `scripts/grant-approval.ps1` | Issues atomic time-bounded execution tokens bound to a spec SHA-256 hash and file manifest. |

---

## Quick Start

### Prerequisites
- Windows 10 / 11 with **PowerShell 5.1+** (or PowerShell 7+)
- **Git** (`core.longpaths` enabled per project automatically)

### 1. Clone & Verify Self-Tests
Both self-test suites run completely isolated with zero leftover residue (`test-workflows.ps1` runs `15 / 15` checks, including `<1s` read-only doc link/anchor, SVG XML, and hygiene sanity verification in `TEST 15`):

```powershell
git clone https://github.com/Gangstar997/Builder-OS.git
cd Builder-OS

powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\test-governance.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\test-workflows.ps1
```

### 2. Initialize an Isolated Project
```powershell
# Interactive startup (prompts to link empty GitHub repo or auto-create via gh)
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\new-project.ps1 -Name "payments-api"

# Or link non-interactively / skip remote prompt in local sandboxes
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\new-project.ps1 -Name "payments-api" -RepoUrl "https://github.com/<user>/payments-api.git"
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\new-project.ps1 -Name "payments-api" -SkipGitHubPrompt
```

### 3. Lock Specs & Issue a Scoped Task Token
```powershell
# Compute deterministic SHA-256 hash of approved architecture
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\verify-hash.ps1 -FilePath ".\projects\payments-api\docs\02-architecture.md"

# Issue an 8-hour token covering only the target implementation & test files
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\grant-approval.ps1 `
  -Project "payments-api" `
  -TaskId "TASK-001" `
  -SpecFile "docs\02-architecture.md" `
  -Files "src\ledger.ts","tests\ledger.test.ts"
```

### 4. Recover State After Any Session Crash
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\status-project.ps1 -Name "payments-api"
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\status-project.ps1 -All
```

### Verified CLI Output Examples (Real Test Captures)

<details>
<summary><strong>1. Empirical Hook & Tamper-Lock Output (<code>scripts/test-governance.ps1</code>)</strong></summary>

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
<summary><strong>3. Workflow, Link & Tamper-Detection Suite (<code>scripts/test-workflows.ps1</code> — 15 / 15 PASSED)</strong></summary>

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
--- Executing Guaranteed Zero-Residue Cleanup ---
Zero-residue verification confirmed: No test directories remain in projects/.
WORKFLOW TEST SUMMARY: 15 / 15 TESTS PASSED
```

</details>

---

## Repository Structure

```text
Builder-OS/
├── AGENTS.md                       # Core Operating Rules 1-14 & slash-command registry
├── README.md                       # Overview, trade-offs, diagrams & quick start
├── CHANGELOG.md                    # Release history (see v1.0.0)
├── CONTRIBUTING.md                 # Contribution rules & self-test requirements
├── LICENSE                         # MIT License (Babu Singh, 2026)
├── .github/                        # Issue & Pull Request templates
├── assets/                         # Hero banner & vector architecture diagrams
├── docs/
│   └── ARCHITECTURE.md             # Deep-dive hook payloads, schemas & protocols
├── .agents/
│   ├── active-context.json         # Active workspace project pointer
│   ├── hooks.json                  # PreToolUse & PostToolUse engine configuration
│   ├── rules/                      # Constitution, governance gates & security baseline
│   ├── skills/                     # 6 native SDD skills
│   ├── subagents/                  # 6 active role definitions
│   ├── subagent-templates/         # 3 specialist role blueprints
│   └── workflows/                  # /delete, /export, /help, /import, /status, /study
├── scripts/                        # 14 zero-dependency PowerShell scripts & test suites
├── templates/standard-project/     # Clean project scaffold with 5 JSON registers
└── projects/                       # Isolated per-initiative workspaces (.gitkeep tracked)
```

---

## Core Operating Rules (1–14)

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

## GitHub Repository Launch & Community Checklist

Recommended settings in **GitHub Repository → Settings / About** to maximize clarity and discovery:
- **About Description:** `Zero-dependency, human-governed AI software engineering OS with PreToolUse hooks, SHA-256 spec locks, scoped approval tokens, and crash-recoverable registers.`
- **Topics:** `ai-agents`, `spec-driven-development`, `tdd`, `governance`, `powershell`, `human-in-the-loop`, `developer-tools`, `agentic-workflows`
- **Social Preview Image:** Upload [assets/builder-os-banner.png](assets/builder-os-banner.png) (`1280×640`, exact `2:1` GitHub Social Preview) in **Settings → General → Social preview** (and optional `1:1` avatar/org mark: [assets/builder-os-icon.png](assets/builder-os-icon.png), `500×500`).
- **Recommended First Release (`v1.0.0`):** Tag `main` as `v1.0.0` with a summary of the 15 workflow tests, empirical governance hook suite, and self-contained verification output.
- **High-Impact Demo Additions (Optional):**
  - Terminal GIF / screenshot showing `test-governance.ps1` catching a **Gate 3 tampered PRD (`deny`)** vs. allowing a scoped token (`allow`).
  - Terminal screenshot showing a **Core Rule 14 Dual-Layer `[ ] 1.`..`[ ] N.` discovery prompt** and `status-project.ps1` crash recovery output.

---

## Contributing & Community

Contributions that strengthen deterministic governance, PowerShell 5.1+ compatibility, or zero-dependency test coverage are welcome! See [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request or use the templates in [.github/](.github).

---

## Author & License

Designed and authored by **Babu Singh**.  
Released under the [MIT License](LICENSE).
