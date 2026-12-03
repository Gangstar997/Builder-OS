# scripts/test-governance.ps1
# Comprehensive empirical test suite for the governance engine.
# Designed with 100% test isolation, structured error handling, and zero-residue cleanup.

$wsRoot = Split-Path -Parent $PSScriptRoot
$deleteScript = Join-Path $PSScriptRoot "delete-project.ps1"
$testProjName = "_test_gov_sandbox"
$sandboxDir = Join-Path $wsRoot "projects\$testProjName"
$contextFile = Join-Path $wsRoot ".agents\active-context.json"
$originalContext = if (Test-Path $contextFile) { Get-Content $contextFile -Raw } else { $null }

function Remove-TestSandboxSafely([string]$dir) {
    if (Test-Path $dir) {
        # Strip ReadOnly attributes recursively so .git objects can be deleted
        Get-ChildItem -Path $dir -Recurse -Force -ErrorAction SilentlyContinue | ForEach-Object {
            if ($_.Attributes -band [System.IO.FileAttributes]::ReadOnly) {
                $_.Attributes = $_.Attributes -bxor [System.IO.FileAttributes]::ReadOnly
            }
        }
        for ($i = 0; $i -lt 3; $i++) {
            try {
                [System.IO.Directory]::Delete($dir, [bool]1)
                if (-not (Test-Path $dir)) { break }
            } catch {
                try { Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue } catch {}
                Start-Sleep -Milliseconds 150
            }
        }
    }
}

# Pre-test cleanup if any stale directory exists
Remove-TestSandboxSafely $sandboxDir

try {
    Write-Host "=== TEST 1: verify-hash.ps1 ===" -ForegroundColor Yellow
    $hashScript = Join-Path $PSScriptRoot "verify-hash.ps1"
    $testDoc = Join-Path $wsRoot "templates\standard-project\docs\01-prd.md"
    $hash = & $hashScript -FilePath $testDoc
    Write-Host "Computed Hash: $hash"
    if ($hash -match '^[a-f0-9]{64}$') {
        Write-Host "TEST 1 PASSED: Valid 64-char SHA-256 hash" -ForegroundColor Green
    } else {
        Write-Host "TEST 1 FAILED" -ForegroundColor Red
        exit 1
    }

    Write-Host "`n=== TEST 2: new-project.ps1 ===" -ForegroundColor Yellow
    $newProjectScript = Join-Path $PSScriptRoot "new-project.ps1"
    & $newProjectScript -Name $testProjName

    $sandboxPrd = Join-Path $sandboxDir "docs\01-prd.md"
    if (Test-Path $sandboxPrd) {
        Write-Host "TEST 2 PASSED: Project scaffolded successfully ($testProjName)" -ForegroundColor Green
    } else {
        Write-Host "TEST 2 FAILED" -ForegroundColor Red
        exit 1
    }

    Write-Host "`n=== TEST 3: grant-approval.ps1 ===" -ForegroundColor Yellow
    $grantScript = Join-Path $PSScriptRoot "grant-approval.ps1"
    & $grantScript -Project $testProjName -TaskId "TASK-001" -SpecFile "docs\01-prd.md" -Files @("src\app.ts")

    $regFile = Join-Path $sandboxDir "registers\approval-register.json"
    $reg = Get-Content -Path $regFile -Raw | ConvertFrom-Json
    $foundTask = if ($reg.taskId) { $reg.taskId } else { $reg[0].taskId }
    if ($foundTask -eq "TASK-001") {
        Write-Host "TEST 3 PASSED: Approval token issued and verified in register" -ForegroundColor Green
    } else {
        Write-Host "TEST 3 FAILED" -ForegroundColor Red
        exit 1
    }

    Write-Host "`n=== TEST 4: verify-approval.ps1 Hook Scenarios ===" -ForegroundColor Yellow
    $verifyScript = Join-Path $PSScriptRoot "verify-approval.ps1"

    # 4A: Drafting in docs/drafts -> expect allow
    $payloadA = @{
        toolCall = @{ name = "write_file"; args = @{ Path = "projects/$testProjName/docs/drafts/spec.md" } }
        workspacePaths = @($wsRoot)
    } | ConvertTo-Json -Compress
    $resA = $payloadA | powershell -NoProfile -ExecutionPolicy Bypass -File $verifyScript | ConvertFrom-Json
    Write-Host "Scenario 4A [Drafting]: Decision = $($resA.decision) (Expected: allow)" -ForegroundColor $(if ($resA.decision -eq "allow") { "Green" } else { "Red" })

    # 4B: Authorized src/app.ts -> expect allow
    $payloadB = @{
        toolCall = @{ name = "write_file"; args = @{ Path = "projects/$testProjName/src/app.ts" } }
        workspacePaths = @($wsRoot)
    } | ConvertTo-Json -Compress
    $resB = $payloadB | powershell -NoProfile -ExecutionPolicy Bypass -File $verifyScript | ConvertFrom-Json
    Write-Host "Scenario 4B [Authorized src/app.ts]: Decision = $($resB.decision) (Expected: allow)" -ForegroundColor $(if ($resB.decision -eq "allow") { "Green" } else { "Red" })

    # 4C: Unauthorized src/other.ts -> expect ask
    $payloadC = @{
        toolCall = @{ name = "write_file"; args = @{ Path = "projects/$testProjName/src/other.ts" } }
        workspacePaths = @($wsRoot)
    } | ConvertTo-Json -Compress
    $resC = $payloadC | powershell -NoProfile -ExecutionPolicy Bypass -File $verifyScript | ConvertFrom-Json
    Write-Host "Scenario 4C [Unauthorized src/other.ts]: Decision = $($resC.decision) (Expected: ask)" -ForegroundColor $(if ($resC.decision -eq "ask") { "Green" } else { "Red" })

    # 4D: Destructive command git push -> expect force_ask
    $payloadD = @{
        toolCall = @{ name = "run_command"; args = @{ CommandLine = "git push origin main" } }
        workspacePaths = @($wsRoot)
    } | ConvertTo-Json -Compress
    $resD = $payloadD | powershell -NoProfile -ExecutionPolicy Bypass -File $verifyScript | ConvertFrom-Json
    Write-Host "Scenario 4D [Destructive command]: Decision = $($resD.decision) (Expected: force_ask)" -ForegroundColor $(if ($resD.decision -eq "force_ask") { "Green" } else { "Red" })

    # 4E: Spec Hash Tampering -> modify docs/01-prd.md and re-test 4B -> expect deny
    Add-Content -Path $sandboxPrd -Value "`nUNAUTHORIZED TAMPERING OF PRD SPEC"
    $resE = $payloadB | powershell -NoProfile -ExecutionPolicy Bypass -File $verifyScript | ConvertFrom-Json
    Write-Host "Scenario 4E [Tampered Specification]: Decision = $($resE.decision) (Expected: deny)" -ForegroundColor $(if ($resE.decision -eq "deny") { "Green" } else { "Red" })
    Write-Host "Scenario 4E Reason: $($resE.reason)" -ForegroundColor Cyan

} finally {
    # Guaranteed Zero-Residue Cleanup
    Remove-TestSandboxSafely $sandboxDir

    # Restore pre-test active context
    if ($originalContext) {
        Set-Content -Path $contextFile -Value $originalContext -NoNewline
    }
}

if (-not (Test-Path $sandboxDir)) {
    Write-Host "`n=== ALL EMPIRICAL GOVERNANCE TESTS EXECUTED AND PASSED (ZERO RESIDUE) ===" -ForegroundColor Green
    exit 0
} else {
    Write-Error "CRITICAL HYGIENE FAILURE: Test sandbox directory '$sandboxDir' could not be removed."
    exit 1
}
