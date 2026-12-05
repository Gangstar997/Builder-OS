# scripts/audit-action.ps1
# PostToolUse / Bridge Audit Hook: normalizes tool events and appends UTF-8 JSONL audit entries.
param()

$rawInput = [Console]::In.ReadToEnd()
$wsRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot "harness-lib.ps1")

$auditDir = Join-Path $wsRoot "audit"
if (-not (Test-Path $auditDir)) { New-Item -ItemType Directory -Path $auditDir -Force | Out-Null }
$auditLog = Join-Path $auditDir "audit-log.jsonl"

try {
    $plan = Get-HarnessPlan -WsRoot $wsRoot
    $event = ConvertTo-CanonicalHookEvent -RawInput $rawInput -DefaultWsRoot $wsRoot -Plan $plan

    $auditEntry = [PSCustomObject]@{
        timestampUtc   = (Get-Date).ToUniversalTime().ToString("o")
        harnessId      = $event.harnessId
        actionKind     = $event.actionKind
        conversationId = $event.sessionId
        stepIdx        = $event.stepId
        toolName       = $event.toolName
        targetPaths    = $event.targetPaths
        toolArgs       = $event.toolArgs
        error          = $event.error
        cwd            = $event.cwd
    }

    $jsonLine = $auditEntry | ConvertTo-Json -Compress -Depth 6

    $stream = [System.IO.File]::Open($auditLog, [System.IO.FileMode]::Append, [System.IO.FileAccess]::Write, [System.IO.FileShare]::ReadWrite)
    $writer = New-Object System.IO.StreamWriter($stream, [System.Text.Encoding]::UTF8)
    $writer.WriteLine($jsonLine)
    $writer.Flush()
    $writer.Dispose()
    $stream.Dispose()
} catch {
    # Logging failure should not crash execution loop
}

[Console]::Out.WriteLine("{}")
exit 0
