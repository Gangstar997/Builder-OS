---
name: sdd-clarify
description: Elicits and clarifies requirements from the Project Owner, eliminating ambiguity before PRD drafting.
---

# SDD Clarify Skill: Requirements Elicitation

Use this skill during Stage 1 (Idea Discovery) and Stage 3 (Requirements Engineering).

## Objective
Convert high-level, unstructured ideas into concrete, unambiguous functional and non-functional requirements.

## Workflow
1. **Interview the Project Owner:** Ask targeted, high-impact questions to clarify:
   - Primary user persona and business intent.
   - Goals (what success looks like).
   - Non-goals (what is explicitly out of scope).
   - Constraints (platform, tech stack, latency, privacy).
2. **Eliminate Ambiguity:**
   - For every vague term ("fast", "scalable", "user-friendly"), replace it with measurable metrics (e.g. "< 200ms p95 latency", "handles 1,000 req/sec").
3. **Output:**
   - Draft requirements saved to `docs/drafts/01-requirements-draft.md`.
   - Submit for Product Lead consolidation.
