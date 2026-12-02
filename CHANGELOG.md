# Changelog

All notable changes to **Builder OS** are documented in this file.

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
