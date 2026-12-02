## Summary
Briefly explain the change and why it improves Builder OS.

## Modified Areas
- [ ] Core scripts (`scripts/`)
- [ ] Rules, skills, subagents, or workflows (`.agents/`, `AGENTS.md`)
- [ ] Project template (`templates/standard-project/`)
- [ ] Documentation or visuals (`README.md`, `docs/`, `assets/`)

## Verification Checklist
- [ ] `powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\test-governance.ps1` passes 100%
- [ ] `powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\test-workflows.ps1` passes **14 / 14**
- [ ] No external runtime dependencies introduced
- [ ] Temporary `audit/` and `projects/_test_*` residue cleaned; `.agents/active-context.json` set to `null`
