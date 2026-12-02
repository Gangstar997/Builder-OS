# Workflow: `/import <source-folder-path> [project-name]`

**Trigger:** `/import <source-folder-path> [project-name]`  
**Role Authority:** Tech Lead / DevOps Engineer  
**Supporting Script:** `scripts/import-project.ps1`  

---

## 1. Description & Purpose
The `/import` slash command seamlessly restores an exported project into the active Organization workspace (`projects/<project-name>`). It preserves the project's complete historical memory (specifications, architecture deltas, task registers, decision logs, and audit trails), syncs fresh host Organization OS governance rules (`.agents/` and `AGENTS.md`), runs cryptographic SHA-256 baseline verification, and presents an immediate Project State Summary so engineers and agents can continue development without loss of context.

---

## 2. Capabilities & Safety Guards

1. **Flexible Source Structure Detection:**
   - **Structured Export Bundles:** Automatically detects root bundles containing `release/` (runnable code) and `<project-name>/` (OS governance files). Copies clean code from `release/` and restores governance memory (`docs/`, `registers/`, `audit/`) from `<project-name>/`.
   - **Direct OS Bundle:** If pointed directly at `<destination>/<project-name>/<project-name>`, automatically detects and merges sibling `../release/` code assets.
   - **Legacy / Flat Exports:** Backward-compatible with flat project exports where `docs/` and `registers/` reside directly at the source path.
2. **Project Name Resolution:**
   - Automatically reads the canonical name from `export-manifest.json` if available.
   - Falls back to `[project-name]` override if specified, the inner OS bundle folder name, or the leaf folder name of the source directory.
   - Enforces strict alphanumeric naming (`^[a-zA-Z0-9_\-]+$`).
3. **Overwrite Guard:**
   - If `projects/<project-name>` already exists in the workspace, prompts the Project Owner for explicit confirmation (`YES`) before overwriting (unless invoked with `-Force`).
4. **Host OS Governance Synchronization:**
   - Automatically provisions fresh, up-to-date Organization OS rules (`.agents/` and `AGENTS.md`) from the host workspace, ensuring imported projects adhere to active organizational governance.
   - Initializes a clean Git repository within the project directory.
5. **Cryptographic Specification Integrity Check:**
   - Automatically checks every approved specification registered in `registers/spec-register.json`.
   - Computes live SHA-256 hashes using `scripts/verify-hash.ps1` and validates them against the locked baseline hashes.
   - Flags any tampering or drift with clear status indicators (`VERIFIED` vs `DRIFT`).
6. **Audit Trail Logging:**
   - Records an `IMPORT_PROJECT` entry in `audit/audit-log.jsonl` with source path, target path, file count, and spec drift status.

---

## 3. Project State Summary Output

Upon completion, the workflow displays:
- Canonical project name and filesystem location.
- Current project lifecycle stage (`DISCOVERY`, `SPECIFY`, `ARCHITECT`, `PLAN`, `EXECUTE`, `VERIFY`, `RELEASE`).
- Task completion metrics (completed vs total registered tasks).
- Specification integrity table displaying individual spec hashes and verification status.
- Next steps for immediate execution.

---

## 4. Invocation Examples

```powershell
# Import project from an exported folder (name auto-detected from manifest):
powershell -File scripts/import-project.ps1 -Source "D:\Exports\split-ledger"

# Import with explicit project name override:
powershell -File scripts/import-project.ps1 -Source "D:\Exports\split-ledger" -ProjectName "split-ledger-v2"

# Automated / non-interactive import:
powershell -File scripts/import-project.ps1 -Source "D:\Exports\split-ledger" -Force
```
