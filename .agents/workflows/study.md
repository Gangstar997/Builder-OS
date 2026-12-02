# Workflow: `/study <project-name>`

**Trigger:** `/study <project-name>`  
**Role Authority:** Chief AI / Product Lead  
**Supporting Script:** `scripts/study-project.ps1`  
**Associated Skill:** `sdd-study`  

---

## 1. Description & Purpose
The `/study` slash command inspects an initiative under `projects/<project-name>`, automatically classifies whether it is a native/exported Organization OS project or an external/incomplete codebase, and enforces the **Gate 0 Study Permission** policy before any code is modified or specifications are drafted.

---

## 2. Classification & Execution Paths

The underlying script (`scripts/study-project.ps1`) offloads all heavy file counts, dependency checks, and pattern scans to PowerShell:

### Path A: Native / Exported OS Project
- **Criteria:** Contains valid `registers/` (`spec-register.json`, `project-register.json`), valid `docs/` (`01-prd.md`, `02-architecture.md`), or an `export-manifest.json`.
- **Action:**
  - Verifies cryptographic SHA-256 hashes of all approved specifications using `scripts/verify-hash.ps1`.
  - Displays a concise project dashboard (version, stage, task progress, spec verification status).
  - Skips redundant study friction and confirms readiness to resume development immediately.

### Path B: External / Unverified / Incomplete Project
- **Criteria:** Missing formal specifications, governance registers, or automated test coverage.
- **Action:**
  - Runs automated structure inspection (extensions, manifests, tests, entrypoints).
  - Flags architectural gaps, hidden dependencies, and technical debt risks.
  - **Locks the project at Gate 0:** Development, code edits, and spec drafting are strictly blocked.

---

## 3. The Strict Refusal Rule (Pushback Handling)

If an external or incomplete project is detected, the agent **must not proceed** without explicit Project Owner Study Permission.

If the user pushes back, dismisses the study requirement, or asks to "just write code" or "patch it right now":
> **Strict Mandate:** Refuse to advance the project without study.
> 
> *"We do not work blindly on half-baked or unstudied projects. Our job is to **deliver the right thing**, not rush into broken or unclear work. We must first understand what exists, identify risks, and align on your true requirements before touching code."*

---

## 4. Study + Brainstorming Procedure (After Permission Is Granted)

Once Study Permission is explicitly granted:
1. **Interactive Brainstorming Interview:** The agent interviews the Project Owner using plain-language questions:
   - *Original Intent:* What was the original purpose?
   - *Current Reality:* What works, what is broken, what is missing?
   - *Keep vs. Discard:* What components should be salvaged vs. rewritten?
   - *Constraints:* Are there specific platforms, languages, or runtime constraints?
   - *Milestone 1 Goal:* What does an acceptable, working first milestone look like?
2. **Synthesis Report:** Draft findings to `docs/drafts/study-report.md`.

---

## 5. Post-Brainstorming Two-Step Confirmation Flow & OS Bootstrapping

Before any PRD or Architecture drafting commences, enforce the two-step confirmation sequence:

### Step 5A: Plan & Intent Verification Check
- Present a clear, plain-language summary report of what was understood from the brainstorming session (what exists, what will be kept/changed, and the exact goal/plan).
- Directly ask the user to verify:
  > *"Is this what you wanted to build and does this match your plan?"*
- If the user points out corrections or changes, refine the summary and re-verify until the user confirms with **Yes**.

### Step 5B: Proceed-to-Specs Confirmation Gate & Full OS Bootstrapping
- Once the user verifies the plan with **Yes**, immediately ask:
  > *"Should we now proceed with creating the PRD, infrastructure, and architecture?"*
- **If the user replies Yes:**
  1. **Bootstrap Missing OS Skeleton (Non-Overwriting):**
     Execute:
     ```powershell
     powershell -File scripts/study-project.ps1 -Name "<project-name>" -Bootstrap
     ```
     This automatically provisions all missing governance structures from `templates/standard-project/` (all 5 registers in `registers/`, `docs/drafts/`, `docs/adr/`, `docs/deltas/`, `audit/`, `.agents/`, `AGENTS.md`, and `README.md`) **without overwriting existing source files**.
  2. **Automatic Lifecycle Transition:**
     Automatically transition into drafting the PRD (`sdd-prd`), architecture (`sdd-architecture`), and subsequent core OS stages (Gate 1 PRD + SHA-256 hash lock -> Gate 2 Architecture + hash lock -> Independent Review Squad -> Task Register + Approval Token -> TDD -> Release Sign-Off) without requiring any extra technical commands from the user.
- **If the user does NOT reply Yes:** Cleanly pause execution and ask the user:
  > *"Understood. What would you like us to do next?"*

---

## 6. Invocation Examples

```powershell
# Interactive project inspection and classification:
powershell -File scripts/study-project.ps1 -Name "my-project"

# Programmatic inspection with structured JSON output:
powershell -File scripts/study-project.ps1 -Name "my-project" -Json

# Bootstrap OS governance skeleton for a studied project (non-overwriting):
powershell -File scripts/study-project.ps1 -Name "my-project" -Bootstrap
```
