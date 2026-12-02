---
name: sdd-architecture
description: Defines system architecture blueprints, module boundaries, data models, and Architecture Decision Records (ADRs).
---

# SDD Architecture Skill: Technical System Design

Use this skill during Stage 6 (System Architecture).

## Objective
Translate an approved PRD into a robust, scalable, and secure system architecture.

## Deliverables
1. **System Architecture Document (`docs/02-architecture.md`):**
   - High-level block diagrams and data flow.
   - Component boundaries and interface contracts.
   - Database schema (ERDs, tables, indexes, migration strategies).
   - API specifications (OpenAPI/Swagger format).
   - Security architecture (Authentication, Authorization, Data encryption at rest/transit).
2. **Architecture Decision Records (`docs/adr/ADR-xxx-[title].md`):**
   - Context, Decision, Consequences, and Alternatives considered.

## Sign-off Gate
The architecture must pass independent review by the **Independent Architecture Reviewer** and **Security Auditor** before presenting to the Project Owner for approval.
