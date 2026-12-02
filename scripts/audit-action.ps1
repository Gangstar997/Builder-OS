# scripts/audit-action.ps1
# PostToolUse Hook: logs executed tools and outcomes into an append-only audit trail.
param()

$rawInput = [Console]::In.ReadToEnd()
$wsRoot = Split-Path -Parent $PSScriptRoot
$auditDir = Join-Path $wsRoot "audit"
if (-not (Test-Path $auditDir)) { New-Item -ItemType Directory -Path $auditDir -Force | Out-Null }
$auditLog = Join-Path $auditDir "audit-log.jsonl"

try {
    $payload = $rawInput | ConvertFrom-Json
    $auditEntry = [PSCustomObject]@{
        timestampUtc   = (Get-Date).ToUniversalTime().ToString("o")
        conversationId = $payload.conversationId
        stepIdx        = $payload.stepIdx
        toolName       = $payload.toolCall.name
        toolArgs       = $payload.toolCall.args
        error          = $payload.error
        cwd            = $payload.cwd
    }
    
    $jsonLine = $auditEntry | ConvertTo-Json -Compress
    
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
