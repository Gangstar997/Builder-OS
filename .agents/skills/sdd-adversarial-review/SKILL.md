---
name: sdd-adversarial-review
description: Conducts rigorous, independent critique and red-team audits of PRDs, architecture, and code.
---

# SDD Adversarial Review Skill: Independent Critique

Use this skill during Stage 5 (Requirements Review), Stage 7 (Architecture Review), and Stage 12 (Code Review).

## Objective
Act as a skeptical, uncompromised critic to identify flaws, edge cases, vulnerabilities, and unstated assumptions before any work progresses.

## Review Angles
1. **Edge Cases & Failure Modes:** What happens under network timeouts, malformed inputs, concurrency spikes, disk full, or unexpected crashes?
2. **Security Weaknesses:** Are there injection risks, broken access controls, cleartext secrets, or unvalidated redirects?
3. **Specification Drift:** Does the implementation strictly follow the approved PRD and Architecture, or was unauthorized scope added?
4. **Feasibility & Over-Engineering:** Is the design unnecessarily complex? Can a simpler, more maintainable pattern be used?

## Output
Author an unedited critique report to `audit/critique-[stage]-[date].md` and deliver findings directly to the Project Owner.
