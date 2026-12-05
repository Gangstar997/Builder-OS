#!/bin/sh
# scripts/invoke-hook.sh
# Cross-OS hook launcher for Builder OS (macOS, Linux, and POSIX Windows shells).
# Resolves pwsh (PowerShell 7+) with Windows powershell.exe fallback; fails closed cleanly if missing.

SCRIPT_NAME="$1"
case "$SCRIPT_NAME" in
  verify-approval.ps1|audit-action.ps1|inspect-hook-payload.ps1) ;;
  *)
    printf '{"decision":"ask","reason":"SECURITY GUARD: Disallowed hook script target requested. Failing closed."}\n'
    exit 0
    ;;
esac

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" 2>/dev/null && pwd)"
TARGET_SCRIPT="$SCRIPT_DIR/$SCRIPT_NAME"

if command -v pwsh >/dev/null 2>&1; then
  exec pwsh -NoProfile -File "$TARGET_SCRIPT"
fi

if command -v powershell.exe >/dev/null 2>&1; then
  exec powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$TARGET_SCRIPT"
fi

# Neither pwsh nor powershell.exe is installed: inspect stdin minimally and fail closed safely
if [ "$SCRIPT_NAME" = "audit-action.ps1" ]; then
  printf '{}\n'
  exit 0
fi

PAYLOAD=""
if [ ! -t 0 ]; then
  PAYLOAD="$(cat 2>/dev/null || true)"
fi

REASON="SECURITY GUARD: PowerShell runtime (pwsh) not found. Install PowerShell 7+ (pwsh) to run Builder OS hooks."
case "$PAYLOAD" in
  *'"hook_event_name"'*|*'"tool_name"'*)
    case "$PAYLOAD" in
      *'"toolCall"'*)
        printf '{"decision":"ask","reason":"%s"}\n' "$REASON"
        ;;
      *)
        printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"%s"}}\n' "$REASON"
        ;;
    esac
    ;;
  *)
    printf '{"decision":"ask","reason":"%s"}\n' "$REASON"
    ;;
esac
exit 0
