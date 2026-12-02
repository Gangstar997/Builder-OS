---
name: sdd-study
description: Evaluates external, imported, or legacy projects, enforces the Study Gate, and conducts structured brainstorming with the Project Owner before planning or coding.
---

# SDD Study & Brainstorming Skill: Legacy & External Project Onboarding

Use this skill when onboarding an existing, external, incomplete, or legacy codebase into the Human-Governed AI Software Development Organization.

---

## 1. The Gate 0 Rule: Mandatory Study Permission

Before writing any code, modifying files in `src/`, or authoring formal specifications for an unverified or external project:
1. You **MUST** obtain explicit **Study Permission** from the Project Owner.
2. Clearly explain **why** we cannot proceed without study:
   - Hidden broken, dead, or half-built logic.
   - Unclear original architecture, dependencies, or unstated assumptions.
   - Security, license, or dependency risks that could compromise the system.
   - Absence of automated tests or specification bounds.

### Strict Refusal on Pushback
If the user declines permission, dismisses the study phase, or insists on "just writing code" or "fixing it quickly" without a study:
> **DO NOT PROCEED. DO NOT ADVANCE THE PROJECT.**
> 
> Respond firmly and respectfully adhering to our core organizational principle:
> *"We do not work blindly on half-baked or unstudied projects. Our job is to **deliver the right thing**, not rush into broken, insecure, or unclear work. We cannot touch code or draft specs until we understand what exists and align on the true goal."*

---

## 2. Automated Structural Inspection

Offload heavy directory scanning, file sizing, and risk classification to PowerShell:
```powershell
powershell -File scripts/study-project.ps1 -Name "<project-name>"
```
- **If `NATIVE_OS_PROJECT`:** Specs and registers are verified; skip re-study and resume standard lifecycle.
- **If `EXTERNAL_OR_INCOMPLETE`:** Review the script's output (manifests found, test presence, identified risks) and present the findings to the Project Owner.

---

## 3. Interactive Brainstorming Protocol (After Permission Is Granted)

Once Study Permission is explicitly granted, conduct a high-impact, plain-language interview. Do not overwhelm the user with implementation trivia; ask direct, fundamental questions:

1. **Original Intent:**
   - *"What were you actually trying to build or achieve when you started this project?"*
2. **Current Reality & Pain Points:**
   - *"What currently works, and what feels broken, clunky, or half-finished?"*
3. **Keep vs. Discard Decisions:**
   - *"Are there specific algorithms, schemas, or components you definitely want to keep, or are you open to replacing/refactoring them?"*
4. **Environment & Platform Constraints:**
   - *"Are there specific language/framework, performance, privacy, or deployment constraints we must preserve?"*
5. **The Real Goal (Milestone 1):**
   - *"What does a working, production-grade first milestone look like to you?"*

---

## 4. Post-Brainstorming Two-Step Confirmation Flow & OS Bootstrapping

After completing the study and brainstorming Q&A, author the summary report in `docs/drafts/study-report.md` and strictly execute this two-step gate before touching any specifications or code:

### Step 1: Plan & Intent Verification Check
- Present a clear, plain-language summary report of what was understood from the brainstorming session:
  - **What exists currently:** Existing code, dependencies, and discovered risks.
  - **What will be kept vs. changed/removed:** Salvageable assets vs. deprecated components.
  - **The exact goal & plan:** Milestone 1 objectives and execution strategy.
- Directly ask the user to verify:
  > *"Is this what you wanted to build and does this match your plan?"*
- **If the user provides corrections or changes:** Refine the summary report and re-verify until the user explicitly confirms with **Yes**.

### Step 2: Proceed-to-Specs Confirmation Gate & Full OS Bootstrapping
- Once the user confirms the plan with **Yes**, immediately ask:
  > *"Should we now proceed with creating the PRD, infrastructure, and architecture?"*
- **If the user replies Yes:**
  1. **Full OS Skeleton Bootstrapping (Non-Overwriting):**
     Execute the automated bootstrap command:
     ```powershell
     powershell -File scripts/study-project.ps1 -Name "<project-name>" -Bootstrap
     ```
     This automatically provisions all missing governance structures from `templates/standard-project/`:
     - All 5 standard registers in `registers/` (`spec-register.json`, `project-register.json`, `task-register.json`, `approval-register.json`, `decision-register.json`).
     - Required documentation scaffolding (`docs/drafts/`, `docs/adr/`, `docs/deltas/`, `docs/00-constitution.md`).
     - Project audit trail (`audit/audit-log.jsonl`).
     - Local agent rules (`.agents/rules.json`) and operating guidelines (`AGENTS.md`, `README.md`).
     - **Strict Non-Overwrite Guarantee:** All existing application source code (`src/`, `tests/`, `package.json`, etc.) is 100% preserved.
  2. **Automatic Lifecycle Transition:**
     Transition directly into drafting the PRD (`sdd-prd`), architecture (`sdd-architecture`), and subsequent core OS stages (Gate 1 PRD + SHA-256 hash lock -> Gate 2 Architecture + hash lock -> Independent Review Squad -> Task Register + Approval Token -> TDD -> Release Sign-Off) without requiring any extra technical commands from the user.
- **If the user does NOT reply Yes:**
  - Pause execution cleanly without altering state.
  - Ask the user:
    > *"Understood. What would you like us to do next?"*
