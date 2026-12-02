# Contributing to Builder OS

Thank you for helping improve **Builder OS**! Because Builder OS enforces deterministic software governance with zero runtime dependencies, every contribution must preserve those guarantees cleanly.

---

## Core Engineering Standards

1. **Zero External Dependencies:** Core scripts must run natively on Windows PowerShell 5.1+ (and `.NET` standard libraries) with Git — do not introduce external package dependencies or build steps.
2. **PowerShell 5.1 Scalar Collection Safety:** Always wrap filtered `Where-Object` or `Get-ChildItem` results with `@(...)` before reading `.Count` so single-item arrays never evaluate as `$null`.
3. **Canonical Path Containment:** Any script reading or mutating paths under `projects/<name>/` must validate names against `^[a-zA-Z0-9_\-]+$` and verify canonical `GetFullPath()` containment.
4. **Zero-Residue Self-Tests:** All tests must clean up sandbox directories under `projects/` and temporary folders under `$env:TEMP`, restoring `.agents/active-context.json`.

---

## Verification Before Opening a Pull Request

Run both self-test suites from the repository root and confirm **100% pass** with zero remaining artifacts:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\test-governance.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\test-workflows.ps1
```

Clean any temporary `audit/` logs created during test runs before committing so `projects/` remains empty (`projects/.gitkeep` only) and `.agents/active-context.json` stays `"activeProject": null`.

---

## Pull Request Expectations
- Reference which script, hook, rule, or workflow doc changed and why.
- Include exact test output from `test-governance.ps1` and `test-workflows.ps1` (`14 / 14 TESTS PASSED`).
- Keep changes focused and minimal without breaking existing hook JSON contracts (`allow`, `ask`, `force_ask`, `deny`).
