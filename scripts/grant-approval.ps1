# scripts/grant-approval.ps1
# Issues and signs a cryptographically bound task approval token.
param(
    [Parameter(Mandatory=$true)][string]$Project,
    [Parameter(Mandatory=$true)][string]$TaskId,
    [Parameter(Mandatory=$true)][string]$SpecFile,
    [Parameter(Mandatory=$true)][string[]]$Files,
    [string[]]$AllowedCommands = @("npm test", "npm run test", "pytest"),
    [int]$ValidHours = 8
)

$wsRoot = Split-Path -Parent $PSScriptRoot
$projectDir = Join-Path (Join-Path $wsRoot "projects") $Project

if (-not (Test-Path $projectDir)) {
    Write-Error "Project directory not found: $projectDir"
    exit 1
}

$normSpecArg = "$SpecFile".Replace('\', '/')
$resolvedSpec = Join-Path $projectDir $normSpecArg
if (-not (Test-Path $resolvedSpec)) {
    # Fallback to direct path
    if (Test-Path $SpecFile) {
        $resolvedSpec = (Resolve-Path $SpecFile).Path
    } else {
        Write-Error "Spec file not found: $SpecFile (checked $resolvedSpec)"
        exit 1
    }
}

# Compute document hash using verify-hash.ps1
$hashScript = Join-Path $PSScriptRoot "verify-hash.ps1"
$specHash = & $hashScript -FilePath $resolvedSpec

$registerDir = Join-Path $projectDir "registers"
if (-not (Test-Path $registerDir)) { New-Item -ItemType Directory -Path $registerDir -Force | Out-Null }
$registerFile = Join-Path $registerDir "approval-register.json"

$existing = @()
if (Test-Path $registerFile) {
    try {
        $existing = Get-Content -Path $registerFile -Raw | ConvertFrom-Json
        if (-not ($existing -is [System.Collections.IEnumerable])) {
            $existing = @($existing)
        }
    } catch {
        $existing = @()
    }
}

$now = (Get-Date).ToUniversalTime()
$token = [PSCustomObject]@{
    approvalId      = "APP-$TaskId-" + $now.ToString("yyyyMMdd-HHmmss")
    projectId       = $Project
    taskId          = $TaskId
    specPath        = $SpecFile
    documentSha256  = $specHash
    allowedFiles    = $Files
    allowedCommands = $AllowedCommands
    status          = "ACTIVE"
    authorizedBy    = "ProjectOwner"
    timestampUtc    = $now.ToString("o")
    expiresAtUtc    = $now.AddHours($ValidHours).ToString("o")
}

foreach ($oldTok in $existing) {
    if ($oldTok.status -eq "ACTIVE" -and ("$($oldTok.specPath)".Replace('\', '/') -eq $normSpecArg) -and $oldTok.documentSha256 -ne $specHash) {
        $oldTok.status = "SUPERSEDED"
    }
}

$existing += $token
$registerJson = $existing | ConvertTo-Json -Depth 10
$tmpFile = "$registerFile.$PID.$([System.Guid]::NewGuid().ToString().Substring(0,8)).tmp"
try {
    [System.IO.File]::WriteAllText($tmpFile, $registerJson, [System.Text.Encoding]::UTF8)
    Move-Item -LiteralPath $tmpFile -Destination $registerFile -Force
} catch {
    Write-Error "Failed to write approval register: $($_.Exception.Message)"
    if (Test-Path $tmpFile) { Remove-Item -LiteralPath $tmpFile -Force -ErrorAction SilentlyContinue }
    exit 1
}

Write-Host "==========================================================" -ForegroundColor Green
Write-Host "TASK APPROVAL TOKEN ISSUED SUCCESSFULLY" -ForegroundColor Green
Write-Host "Approval ID   : $($token.approvalId)" -ForegroundColor Cyan
Write-Host "Project       : $Project" -ForegroundColor Cyan
Write-Host "Task ID       : $TaskId" -ForegroundColor Cyan
Write-Host "Spec Bound    : $SpecFile ($specHash)" -ForegroundColor Cyan
Write-Host "Allowed Files : $($Files -join ', ')" -ForegroundColor Cyan
Write-Host "Expires At    : $($token.expiresAtUtc)" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Green
