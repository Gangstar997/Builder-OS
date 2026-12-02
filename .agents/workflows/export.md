# Workflow: `/export [project-name] <destination-folder>`

**Trigger:** `/export [project-name] <destination-folder>`  
**Role Authority:** Tech Lead / DevOps Engineer  
**Supporting Script:** `scripts/export-project.ps1`  

---

## 1. Description & Purpose
The `/export` slash command packages a complete, portable copy of an initiative with its full governance memory. Unlike ephemeral archive scripts that discard context, this portable export preserves all specifications, registers, decisions, and audit trails so that the project can be seamlessly re-imported into any instance of the Organization OS without losing lifecycle progress.

---

## 2. Capabilities & Safety Guards

1. **Auto-Detection:**
   - If `[project-name]` is omitted, the workflow automatically scans `projects/` and targets the active / most recently modified project directory.
2. **Destination Containment Check:**
   - Validates that `<destination-folder>` does not resolve inside the source project directory or equal the source project path to prevent recursive copying loops.
3. **Clean Hosting & OS Governance Separation:**
   - Packages files under `<destination-folder>/<project-name>/` in two distinct directories:
     - **`release/`**: Clean runnable project code and assets (`src/`, `data/`, `package.json`, etc.) ready for hosting and deployment, with **zero** OS governance or metadata files (`docs/`, `registers/`, `audit/`, `.agents/`, `AGENTS.md`).
     - **`<project-name>/`**: Complete Organization OS governance bundle (`docs/` including PRDs, architecture specifications, and ADRs; `registers/`; `audit/`; and cryptographic baseline manifest) retaining the project's actual name to prevent generic bundle collisions when archiving or managing multiple initiatives.
   - **Machine-Specific Exclusions (Synced Fresh Upon Import):**
     - `.git/` (local repository metadata)
     - `node_modules/` (ephemeral dependencies)
4. **Export Manifest (`export-manifest.json`) & Explanatory `README.md`:**
   - Automatically generated at the root of the exported folder (and inside `<project-name>/`):
     - `README.md`: Explains which folder is for hosting (`release/`) and which is for OS re-import/update (`<project-name>/`).
     - `export-manifest.json`: Records project metadata, lifecycle stage, tasks summary, bundle structure, and cryptographic SHA-256 spec hashes.

---

## 3. Workflow Procedure

1. **Path Resolution & Validation:**
   - Resolves source path `projects/<project-name>`.
   - Resolves target export path `<destination-folder>/<project-name>`.
   - Verifies safety constraints.
2. **Transfer:**
   - Copies clean project assets and governance memory into the destination folder.
3. **Manifest Generation:**
   - Compiles and writes `export-manifest.json` into the root of the exported directory.
4. **Audit Trail:**
   - Appends an audit record to `audit/audit-log.jsonl` with action `EXPORT_PROJECT`, source path, destination path, and file count.

---

## 4. Invocation Examples

```powershell
# Export specific project:
powershell -File scripts/export-project.ps1 -Name "split-ledger" -Destination "D:\Exports"

# Auto-detect latest active project and export:
powershell -File scripts/export-project.ps1 -Destination "D:\Exports"
```
