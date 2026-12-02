# Governance Gates & Anti-Fatigue Policy
**Document ID:** ORG-GOV-001  
**Scope:** Workspace-Wide Governance Rules  
**Status:** Enforced via Antigravity Hooks and PowerShell Engine

---

## 1. The Hard Governance Gates (Mandatory PO Approval)
The following actions cannot be automated or bypassed by any agent. They require explicit Project Owner sign-off:

0. **Gate 0: Study Permission on External / Incomplete Code:**
   - No code modifications, task execution, or specification drafting may occur on unverified or external codebases without explicit PO Study Permission.
   - If pushed to bypass study, agents must strictly refuse.
1. **Gate 1: PRD & Requirements Approval:**
   - Must follow **Core Rule 14 Discovery**: multi-round iterative clarification (a single round never closes discovery) using Dual-Layer formatting (plain-language impact + `[Tech: ...]` tag), unbounded `[ ] 1.`..`[ ] N.` dynamic `[Single-Select]`/`[Multi-Select]` options + `[ ] Custom: <type your own requirement or override>` + Quick-Reply Template (`Q1: [...] | Q2: [...] | Custom: ...`), Proactive Partner Advisory on risks/contradictions, and explicit Project Owner sign-off on **100% clarity** across edge cases, security/data boundaries, and `NG-*` Non-Goals before `docs/01-prd.md` can be locked.
   - Elicited requirements, user stories, and Gherkin acceptance criteria must be signed off by the PO before architecture design begins.
   - Registers PRD SHA-256 baseline hash in `registers/spec-register.json`.
2. **Gate 2: System Architecture & ADR Approval:**
   - System design, database schemas, API contracts, and technology stack selection must be signed off by the PO before technical task breakdown.
   - Registers Architecture SHA-256 baseline hash in `registers/spec-register.json`.
3. **Gate 3: Scope & Specification Drift:**
   - Any proposed modification to approved PRDs or Architecture requires a formal `DELTA-*` Specification Delta proposal resolved via iterative Rule 14 clarity rounds and PO re-approval before re-locking hashes.
   - Modifying an approved document hash automatically invalidates all existing implementation task approvals.
4. **Gate 4: Destructive & External Shell Execution:**
   - Any shell command matching destructive patterns (`git push`, package deployment, external network outbound calls, file deletion outside project scope) triggers a hard block or `force_ask` confirmation prompt.
5. **Gate 5: Production Release Sign-Off:**
   - Release package, documentation, and final deployment authorization requires explicit PO sign-off.

---

## 2. Autonomous Execution Within Approved Scope
To eliminate "approval fatigue" and maintain developer velocity:
1. Once a task ticket is authorized by the PO with:
   - Specific Task ID
   - Declared target file manifest (e.g. `src/services/auth.ts`, `tests/services/auth.test.ts`)
   - Document SHA-256 binding
2. The Engineering agent is granted autonomous permission to:
   - Read files across the workspace.
   - Author draft notes in `docs/drafts/`.
   - Implement unit tests and production code within the declared file manifest.
   - Run local unit tests and linters (`npm test`, `pytest`).
3. If the agent attempts to modify a file outside the declared manifest, the `verify-approval.ps1` hook immediately blocks execution.
