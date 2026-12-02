---
name: sdd-tdd
description: Enforces strict Test-Driven Development (TDD) during code implementation.
---

# SDD TDD Skill: Test-Driven Development

Use this skill during Stage 11 (Controlled Implementation).

## Hard Rule
**No production code may be written without a preceding failing test.**

## The TDD Cycle
1. **Red (Write Failing Test):**
   - Author a targeted unit/integration test in `tests/` asserting the required behavior from the task ticket.
   - Run the test suite (`npm test`, `pytest`) and verify that the test fails with the expected assertion error.
2. **Green (Write Minimal Code):**
   - Write the simplest code in `src/` to make the test pass.
   - Re-run the test suite and verify it passes with zero errors.
3. **Refactor:**
   - Clean up code, remove duplication, and ensure adherence to style guides without breaking existing tests.
4. **Scope Verification:**
   - Ensure only files declared in the active task ticket were touched.
