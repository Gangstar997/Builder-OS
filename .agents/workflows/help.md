# Workflow: `/help`

**Trigger:** `/help`  
**Role Authority:** All Agents (Chief AI Coordinator)  
**Supporting Files:** `AGENTS.md`, `.agents/rules/01-governance-gates.md`, `scripts/*.ps1`

---

## 1. Description & Purpose
The `/help` slash command renders a structured, on-demand command and governance reference for the Project Owner. Whenever the Project Owner invokes `/help`, BuilderOS displays all operational slash commands, the full Governance Gate lifecycle (`Gate 0`–`Gate 5` + `DELTA-*` changes), and how isolated per-project Git & GitHub milestone checkpointing works.

---

## 2. Output Template (Display Directly to Project Owner)

### A. Operational Slash Commands

| Command | Script Equivalent | Purpose & Example |
| :--- | :--- | :--- |
| **`/new <project-name>`** | `scripts/new-project.ps1 -Name "<name>"` | Scaffolds isolated `projects/<name>/`, initializes `.git` (`main`), switches active context, and enforces the Startup GitHub Remote Gate.<br>Example: `.\scripts\new-project.ps1 -Name "payments-api"` |
| **`/status [project-name]`** | `scripts/status-project.ps1 [-Name "<name>"] [-All] [-Json]` | Reconstructs live stage, `GitHubRemote` status, task counts, active tokens, SHA-256 spec integrity, and next recommended action from disk.<br>Example: `.\scripts\status-project.ps1 -All` |
| **`/switch <project-name>`** | `scripts/switch-project.ps1 -Name "<name>"` | Atomically switches `.agents/active-context.json` to `<project-name>` to prevent cross-project collisions.<br>Example: `.\scripts\switch-project.ps1 -Name "payments-api"` |
| **`/study <project-name>`** | `scripts/study-project.ps1 -Name "<name>" [-Bootstrap]` | Inspects a project as `NATIVE_OS` or `EXTERNAL_OR_INCOMPLETE`, enforces Gate 0 Study Permission, and bootstraps native governance without overwriting source.<br>Example: `.\scripts\study-project.ps1 -Name "legacy-app" -Bootstrap` |
| **`/export [project] <dest>`** | `scripts/export-project.ps1 [-Name "<name>"] -Destination "<dir>"` | Exports separated `release/` runtime code + `<project>/` governance memory (`docs/`, `registers/`, `audit/`) + `export-manifest.json`.<br>Example: `.\scripts\export-project.ps1 -Name "payments-api" -Destination "C:\exports"` |
| **`/import <src> [project]`** | `scripts/import-project.ps1 -Source "<dir>" [-ProjectName "<name>"]` | Restores an exported bundle into `projects/<name>/`, syncs host OS rules, and verifies SHA-256 hashes (`[DRIFT]` alert on mismatch).<br>Example: `.\scripts\import-project.ps1 -Source "C:\exports\payments-api"` |
| **`/delete <project-name>`** | `scripts/delete-project.ps1 -Name "<name>"` | Validates canonical path containment, prints file/size summary, requires `YES` confirmation, handles read-only `.git` objects, and logs deletion.<br>Example: `.\scripts\delete-project.ps1 -Name "payments-api"` |
| **`/help`** | — | Displays this command reference, Governance Gates (`0`–`5`), `DELTA-*` change rules, and GitHub checkpoint automation. |

---

### B. Governance Lifecycle (`Gate 0` – `Gate 5`) & `DELTA-*` Mid-Build Changes

1. **Gate 0 — Study Permission:** External or incomplete codebases require explicit PO Study Permission (`sdd-study` + `/study`) before drafting specs or modifying code.
2. **Gate 1 — PRD & SHA-256 Lock:** Author `docs/01-prd.md` with Gherkin criteria; after Adversarial Critic review and PO sign-off, lock its LF-normalized SHA-256 hash in `registers/spec-register.json`.
3. **Gate 2 — Architecture & ADRs:** Author `docs/02-architecture.md` + `docs/adr/ADR-*.md` bound to the locked PRD hash; after independent review and PO sign-off, lock the architecture SHA-256 hash.
4. **Gate 3 — Scoped Task Tokens, Strict TDD & `DELTA-*` Lock:**
   - Issue scoped tokens via `scripts/grant-approval.ps1` declaring exact `allowedFiles` and bound `documentSha256`.
   - Implement strictly via Red-Green-Refactor (`tests/` failing test first, then lean `src/` code). `verify-approval.ps1` blocks unscoped edits (`ask`) and altered specs (`deny`).
   - Mid-build requirement or architecture changes require a formal `DELTA-*` proposal under `docs/deltas/` and PO re-approval before re-locking hashes.
5. **Gate 4 — Shell Safety Guard & Post-Task Audit:** `verify-approval.ps1` intercepts destructive/outbound shell commands (`git push`, `npm publish`, `rmdir /s`, `Remove-Item ... -Recurse -Force`, `drop table/database`, etc.) with `force_ask`. Every task undergoes dead-code/debt inspection and passing test verification before closure.
6. **Gate 5 — Export & Release Sign-Off:** Verify `RELEASE` state via `/status`, obtain final PO authorization, and produce separated deliverable artifacts via `/export`.

---

### C. Automated Per-Project Git & GitHub Versioning

- **Isolated Per-Project Repository:** Each initiative under `projects/<project-name>/` owns its own isolated `.git` repository on branch `main` (configured cleanly alongside OS-level registers).
- **Startup Remote Gate:** During `/new` and prior to Gate 1, BuilderOS verifies `git remote get-url origin` (`CONNECTED: <url>` vs. `NOT_CONNECTED`) and guides the PO to connect an empty GitHub repository.
- **Automated Milestone Checkpoints:** Once `origin` is connected, BuilderOS commits and pushes milestone checkpoints automatically after:
  1. **Gate 1 PRD SHA-256 Lock**
  2. **Gate 2 Architecture & ADR SHA-256 Lock**
  3. **Each passing Gate 3 TDD task**
  4. **Approved `DELTA-*` specification updates**
- **Offline Safety Queueing:** If disconnected from the network, milestone commits still record cleanly to `projects/<project-name>/.git` locally and sync queued commits on the next online checkpoint.
- **Post-Push Read-Only Verification:** After milestone pushes or documentation updates, run a fast read-only check (`git status -sb`, `git ls-remote origin`, and `scripts/test-workflows.ps1` doc/link sanity check) and report findings rather than looping edits/pushes automatically.

---

### D. Core Rule 14 — Dual-Layer, Dynamic-Option & Iterative-Clarity Discovery

During `/new`, `/study`, or `DELTA-*` change discovery:
1. **Dual-Layer Clarity:** Every question, option, or trade-off pairs a jargon-free plain-language explanation with a concise `[Tech: ...]` technical precision tag.
2. **Unbounded Dynamic Options + Custom Input:** Never cap choices at 3 or 4; list `N` relevant `[ ] 1.`..`[ ] N.` options marked `[Single-Select]` or `[Multi-Select]`, always end with `[ ] Custom: <type your own requirement or override>`, and provide a **Quick-Reply Template** (`Q1: [...] | Q2: [...] | Custom: ...`).
3. **100% Clarity Before Locking:** A single round never ends discovery; BuilderOS audits every round for edge cases, security/data boundaries, and `NG-*` Non-Goals until 100% clarity is achieved and explicitly confirmed—never locking `01-prd.md` or a `DELTA-*` revision early.
4. **Proactive Partner Advisory:** Candidly warn against risky, contradictory, or suboptimal choices with plain + `[Tech: ...]` rationale and propose a safer alternative before locking.
