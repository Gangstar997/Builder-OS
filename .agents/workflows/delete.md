# Workflow: `/delete <project-name>`

**Trigger:** `/delete <project-name>`  
**Role Authority:** Chief AI / Tech Lead under explicit Project Owner confirmation  
**Supporting Script:** `scripts/delete-project.ps1`  

---

## 1. Description & Purpose
The `/delete` slash command cleans up obsolete, archived, or decommissioned software initiatives from `projects/<project-name>`. It guarantees that deletions are contained strictly within the designated project folder, leaving the base Organization OS, core governance files, scripts, and sibling projects completely untouched.

---

## 2. Security & Path Traversal Guards
1. **Name Validation:** The project name must consist strictly of alphanumeric characters, hyphens, and underscores (`^[a-zA-Z0-9_\-]+$`).
2. **Containment Verification:** The script resolves the full canonical path of `projects/<project-name>` and verifies it begins with the workspace's canonical `projects/` directory. Path traversal attempts (e.g. `../`, `/`, `C:\`, `.`) are blocked with a security violation.
3. **Protected Core OS:** Core organization folders (`.agents/`, `scripts/`, `templates/`, `audit/`, `AGENTS.md`) can never be targeted.

---

## 3. Workflow Procedure

1. **Inspection & Sizing:**
   - The script scans `projects/<project-name>`.
   - Computes total file count, directory count, and total disk usage.
   - Displays the pre-deletion summary table to the Project Owner.

2. **Human Authorization:**
   - Prompts the Project Owner for confirmation (`Type 'YES' to confirm`).
   - If confirmation is not provided or cancelled, deletion is aborted.
   - Can be invoked with `-Force` only when explicitly authorized in a parent automation.

3. **Execution & Audit Trail:**
   - Deletes the folder cleanly via safe filesystem calls.
   - Appends an audit event to `audit/audit-log.jsonl` with action `DELETE_PROJECT`, timestamp, file count, and authorized user.

---

## 4. Invocation Examples

```powershell
# Interactive deletion with confirmation prompt:
powershell -File scripts/delete-project.ps1 -Name "my-project"

# Explicit automated execution:
powershell -File scripts/delete-project.ps1 -Name "my-project" -Force
```
