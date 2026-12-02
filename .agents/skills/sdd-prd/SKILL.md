---
name: sdd-prd
description: Authors rigorous Product Requirement Documents (PRDs) with user stories, Gherkin acceptance criteria, and traceability.
---

# SDD PRD Skill: Product Requirements Specification

Use this skill during Stage 4 (PRD Creation).

## Objective
Author a comprehensive, implementation-ready PRD that serves as the baseline for system architecture.

## Document Structure (`docs/01-prd.md`)
1. **Executive Summary & Problem Statement**
2. **User Personas & Use Cases**
3. **Functional Requirements (FR-001 to FR-xxx):**
   - Each requirement must feature Gherkin acceptance criteria:
     ```gherkin
     Scenario: Successful user login
       Given a registered user with valid credentials
       When the user submits the login form
       Then a JWT token is returned with status 200
     ```
4. **Non-Functional Requirements (NFR-001 to NFR-xxx):** Performance, security, reliability.
5. **Out of Scope (Anti-Goals)**
6. **Requirements Traceability Matrix (RTM)**

## Sign-off Gate
Once drafted, the PRD must be submitted to the **Adversarial Critic** for independent review before requesting Project Owner approval.
