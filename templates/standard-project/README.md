# Project Initiative Baseline

This initiative was instantiated from the Human-Governed AI Software Development Organization OS. It operates under the authority of the **Project Owner (PO)** using Spec-Driven Development (SDD), cryptographic specification locking, and strict Test-Driven Development (TDD).

---

## 1. Project Lifecycle Stages

Every initiative progresses through standard governance gates:

1. **Stage 1: Discovery & Clarification (GitHub Remote Gate Required Before Gate 1)**
   - Verify `git remote get-url origin` is connected (and push initial baseline commit) for immutable version history and disaster/crash protection.
   - Requirements elicitation with the Project Owner (`sdd-clarify`).
   - Draft notes authored in `docs/drafts/`.
2. **Stage 2: PRD Specification (Gate 1 Sign-Off)**
   - Authoring structured PRD with user stories and Gherkin acceptance criteria (`docs/01-prd.md`).
   - Cryptographic SHA-256 baseline hash computed and locked in `registers/spec-register.json`.
3. **Stage 3: System Architecture & ADRs (Gate 2 Sign-Off)**
   - System design, module contracts, data schemas, and Architecture Decision Records (`docs/02-architecture.md`, `docs/adr/`).
   - Cryptographic SHA-256 architecture hash locked in `registers/spec-register.json`.
4. **Stage 4: Task Decomposition & Approval Token Issuance**
   - Atomic tasks defined in `registers/task-register.json`.
   - PO issues document-bound Task Approval Tokens recorded in `registers/approval-register.json`.
5. **Stage 5: Controlled TDD Implementation**
   - Tech Lead implements strictly via the Red-Green-Refactor cycle.
   - Execution is restricted strictly to files and test commands declared in the active task approval token.
6. **Stage 6: Independent Review Squad Audit**
   - Independent audit by Adversarial Critic and Security Auditor.
   - Critique and verification logs stored in `audit/`.
7. **Stage 7: Production Release (Gate 5 Sign-Off)**
   - Final release validation and status recording in `registers/project-register.json`.

---

## 2. Directory Layout

```text
├── docs/                      # Specifications, Architecture, and Decision Records
│   ├── 00-constitution.md     # Governance constitution reference
│   ├── 01-prd.md              # Product Requirements Document (PRD)
│   ├── 02-architecture.md     # System Architecture & Technical Specifications
│   ├── adr/                   # Architecture Decision Records (ADRs)
│   ├── deltas/                # Formal specification change proposals (Deltas)
│   └── drafts/                # Unrestricted drafting area for requirement notes
├── registers/                 # Cryptographic and Governance Memory Registers
│   ├── approval-register.json # Active and historical task approval tokens
│   ├── decision-register.json # Recorded architectural and project decisions
│   ├── project-register.json  # Project lifecycle stage, version, and metadata
│   ├── spec-register.json     # Locked SHA-256 hashes of approved specifications
│   └── task-register.json     # Work breakdown structure and task statuses
├── src/                       # Production application code (gated by PreToolUse hook)
├── tests/                     # Automated test suites (TDD unit and integration tests)
├── audit/                     # Project-level audit trail and review reports
│   └── audit-log.jsonl        # Append-only chronological audit log
├── .agents/                   # Local agent rules and hook configs
└── AGENTS.md                  # Project-specific operating guidelines
```

---

## 3. Core Operating Rules

- **No Code Without Spec:** Never write code in `src/` without an approved PRD, Architecture, and an active Task Approval Token.
- **TDD Mandate:** Every feature or bug fix must begin with a failing test (`tests/`) before implementation code is written (`src/`).
- **Cryptographic Traceability:** Any modification to approved specifications revokes active task approval tokens until reviewed and re-approved by the Project Owner.
