# Security, Secrets, and Execution Sandbox Rules
**Document ID:** ORG-SEC-001  
**Scope:** Workspace-Wide Security Baseline  
**Status:** Enforced

---

## 1. Zero-Secrets Policy
1. No API keys, passwords, database connection strings with credentials, or personal access tokens (PATs) may be placed in:
   - Chat prompts or message board posts
   - Markdown documents (`docs/`)
   - Registers (`registers/`)
   - Source code files (`src/`)
   - Test files (`tests/`)
2. Local development secrets must reside in git-ignored `.env.local` files, and dummy templates must be provided in `.env.example`.

## 2. Windows Environment & Path Sanitization
1. All file paths must be handled safely across Windows backslashes (`\`) and tool forward slashes (`/`).
2. Long paths must be supported (`git config --system core.longpaths true`).
3. Text files and markdown documents must normalize line endings (`LF`) prior to SHA-256 calculation to ensure deterministic cryptographic hashing across different Git configurations.

## 3. Shell Execution Boundaries
1. Unrestricted shell access is strictly prohibited.
2. Destructive commands (such as recursive directory deletions `rmdir /s /q` or `Remove-Item -Recurse -Force`, formatting, partition operations, registry modifications, or external uploads) are blocked by the PreToolUse hook.
3. Network access is restricted to package manager installations (`npm install`, `pip install`) when specifically required by a task ticket.
