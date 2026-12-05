# Changelog

All notable changes to **Builder OS** are documented in this file.

## [2.0.0] - 2026-12-05

### Added
- **Declarative Multi-Tool Data Plan (`.agents/harness-plan.json`) & Shared Helper (`scripts/harness-lib.ps1`):**
  - Defines auto-detection signals (`envVars`, `workspaceMarkers`, `cliCommands`), instruction targets, honest capability tiers (`native-pre-post`, `cli-bridge`, `rule-only`), tool category mappings (`shell_exec`, `file_write`, `file_edit`, `read_only`), and abstract model tiers (`reasoning`, `fast`) for `antigravity`, `claude-code`, `codex`, `openclaw`, `hermes`, and a fail-closed `custom` template.
- **Data-Driven Harness Auto-Detect & Setup Generator (`scripts/setup-harness.ps1`):**
  - Detects present AI tools (`-DetectOnly`) and generates tool-native instruction/hook/bridge files (`CLAUDE.md`, `.claude/settings.json`, `.claude/commands/builder-os.md`, `.codex/builder-os-bridge.json`, `.openclaw/BUILDER_OS_RULES.md`, `.hermes/BUILDER_OS_RULES.md`, or custom tool rule files) from `.agents/harness-plan.json` without bloating core scripts.
- **Canonical Hook Bridge & Fail-Closed Enforcement (`scripts/verify-approval.ps1` & `scripts/audit-action.ps1`):**
  - Normalizes Antigravity, Claude Code (`PreToolUse`/`PostToolUse` + `MultiEdit`), and canonical CLI bridge payloads into one internal event/verdict contract.
  - Translates `force_ask` upward (`ask`) on 3-state hook adapters without ever downgrading security escalation.
  - Fails closed (`ask`) on unmapped/unknown tools, empty/malformed payloads, corrupted `harness-plan.json`, out-of-workspace writes, and control-plane edits (`.agents/`, `.claude/`, `.codex/`, `.openclaw/`, `.hermes/`, `scripts/`, `registers/`, `AGENTS.md`, `CLAUDE.md`).
- **Untrusted Harness Isolation (`/export`, `/import`, `/study`, `/status`):**
  - `export-project.ps1` strips all generated harness files from `release/` deliverables; `import-project.ps1` strips and logs untrusted source hook/harness configs instead of copying them; `study-project.ps1` warns `[UNTRUSTED_HOOKS_IGNORED]` on external hook files without executing them; `status-project.ps1` reports active harness & mode.
- **Cross-OS Support (`Windows`, `macOS`, `Linux`):**
  - Added POSIX hook launcher (`scripts/invoke-hook.sh`, `#!/bin/sh`, strict `LF`, fail-closed `ask` JSON if `pwsh` is missing), shared `Get-PowerShellExecutable` resolver (`pwsh` preferred, `powershell.exe` fallback), cross-OS `.agents/hooks.json` + `.claude/settings.json` invocation, forward-slash path normalization across scripts and imported registers, POSIX Gate 4 destructive command guards (`rm -rf`, `mkfs.`, `dd`, `chmod -R 777 /`), and `.gitattributes` LF rules.

## [1.0.0] - 2026-12-02

### Added
- **Deterministic Governance Hook Engine (`.agents/hooks.json`):**
  - `PreToolUse` (`scripts/verify-approval.ps1`) enforcing token-bound `src/` writes, Gate 4 destructive/external `run_command` escalation (`force_ask`), and Gate 3 `SECURITY LOCK` (`deny`) on modified specifications.
  - `PostToolUse` (`scripts/audit-action.ps1`) logging chronological UTF-8 JSONL tool events to `audit/audit-log.jsonl`.
- **Cryptographic Spec Locking (`scripts/verify-hash.ps1` & `scripts/grant-approval.ps1`):**
  - LF-normalized UTF-8 SHA-256 hashing resilient to `core.autocrlf` differences.
  - Atomic time-bounded Task Approval Tokens bound to `documentSha256` and exact `allowedFiles`.
- **Isolated Multi-Project Lifecycle CLI (`scripts/` & `.agents/workflows/`):**
  - `/new` (`new-project.ps1`), `/status` (`status-project.ps1`), `/switch` (`switch-project.ps1`), `/study` (`study-project.ps1`), `/export` (`export-project.ps1`), `/import` (`import-project.ps1`), `/delete` (`delete-project.ps1`), and `/help` (`.agents/workflows/help.md`).
  - Dual-folder separated export (`release/` runtime code vs. `<project>/` governance memory + `export-manifest.json`).
- **Role-Separated Subagents & Native SDD Skills (`.agents/`):**
  - 6 active roles (`chief-ai`, `product-lead`, `chief-architect`, `tech-lead`, `adversarial-critic`, `security-auditor`), 3 specialist templates, and 6 native SDD skills (`sdd-clarify`, `sdd-prd`, `sdd-architecture`, `sdd-tdd`, `sdd-adversarial-review`, `sdd-study`).
- **Core Operating Rules `1`–`14` (`AGENTS.md`):**
  - **Rule 12:** Signature BuilderOS first-run onboarding greeting.
  - **Rule 13:** Mandatory startup GitHub Remote Gate and isolated per-project milestone checkpoint automation.
  - **Rule 14:** Dual-Layer (`[Tech: ...]`), unbounded dynamic options (`[Single-Select]`/`[Multi-Select]` + Custom), multi-round clarity confirmation (`NG-*` Non-Goals), and Proactive Partner Advisory.
- **Documentation, Visuals & Self-Test Suites:**
  - Zero-residue automated test suites (`scripts/test-governance.ps1` and `scripts/test-workflows.ps1` — 15/15 checks including read-only doc link, SVG XML, and hygiene sanity verification).
  - Vector architecture & lifecycle diagrams (`assets/`), deep-dive [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md), [CONTRIBUTING.md](CONTRIBUTING.md), and `.github/` templates.
