# scripts/inspect-hook-payload.ps1
# Empirical diagnostic script: logs exact Antigravity hook JSON payload to audit/hook-payload-debug.json
param()

$rawInput = [Console]::In.ReadToEnd()

$wsRoot = Split-Path -Parent $PSScriptRoot
$auditDir = Join-Path $wsRoot "audit"
if (-not (Test-Path $auditDir)) {
    New-Item -ItemType Directory -Path $auditDir -Force | Out-Null
}

$debugLog = Join-Path $auditDir "hook-payload-debug.json"

$entry = [PSCustomObject]@{
    capturedAtUtc = (Get-Date).ToUniversalTime().ToString("o")
    rawPayload    = try { $rawInput | ConvertFrom-Json } catch { $rawInput }
}

Add-Content -Path $debugLog -Value ($entry | ConvertTo-Json -Depth 10)

$response = @{
    decision = "allow"
    reason   = "Diagnostic payload captured successfully"
}
[Console]::Out.WriteLine(($response | ConvertTo-Json -Compress))
exit 0
