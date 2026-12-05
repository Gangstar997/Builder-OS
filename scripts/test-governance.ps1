# scripts/test-governance.ps1
# Comprehensive empirical test suite for the governance engine.
# Designed with 100% test isolation, structured error handling, and zero-residue cleanup.

$wsRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot "harness-lib.ps1")
$psExe = Get-PowerShellExecutable
$deleteScript = Join-Path $PSScriptRoot "delete-project.ps1"
$testProjName = "_test_gov_sandbox"
$sandboxDir = Join-Path (Join-Path $wsRoot "projects") $testProjName
$contextFile = Join-Path $wsRoot ".agents/active-context.json"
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
    $testDoc = Join-Path $wsRoot "templates/standard-project/docs/01-prd.md"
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

    $sandboxPrd = Join-Path $sandboxDir "docs/01-prd.md"
    if (Test-Path $sandboxPrd) {
        Write-Host "TEST 2 PASSED: Project scaffolded successfully ($testProjName)" -ForegroundColor Green
    } else {
        Write-Host "TEST 2 FAILED" -ForegroundColor Red
        exit 1
    }

    Write-Host "`n=== TEST 3: grant-approval.ps1 ===" -ForegroundColor Yellow
    $grantScript = Join-Path $PSScriptRoot "grant-approval.ps1"
    & $grantScript -Project $testProjName -TaskId "TASK-001" -SpecFile "docs\01-prd.md" -Files @("src\app.ts")

    $regFile = Join-Path $sandboxDir "registers/approval-register.json"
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
    $resA = $payloadA | & $psExe -NoProfile -File $verifyScript | ConvertFrom-Json
    Write-Host "Scenario 4A [Drafting]: Decision = $($resA.decision) (Expected: allow)" -ForegroundColor $(if ($resA.decision -eq "allow") { "Green" } else { "Red" })

    # 4B: Authorized src/app.ts -> expect allow
    $payloadB = @{
        toolCall = @{ name = "write_file"; args = @{ Path = "projects/$testProjName/src/app.ts" } }
        workspacePaths = @($wsRoot)
    } | ConvertTo-Json -Compress
    $resB = $payloadB | & $psExe -NoProfile -File $verifyScript | ConvertFrom-Json
    Write-Host "Scenario 4B [Authorized src/app.ts]: Decision = $($resB.decision) (Expected: allow)" -ForegroundColor $(if ($resB.decision -eq "allow") { "Green" } else { "Red" })

    # 4C: Unauthorized src/other.ts -> expect ask
    $payloadC = @{
        toolCall = @{ name = "write_file"; args = @{ Path = "projects/$testProjName/src/other.ts" } }
        workspacePaths = @($wsRoot)
    } | ConvertTo-Json -Compress
    $resC = $payloadC | & $psExe -NoProfile -File $verifyScript | ConvertFrom-Json
    Write-Host "Scenario 4C [Unauthorized src/other.ts]: Decision = $($resC.decision) (Expected: ask)" -ForegroundColor $(if ($resC.decision -eq "ask") { "Green" } else { "Red" })

    # 4D: Destructive command git push -> expect force_ask
    $payloadD = @{
        toolCall = @{ name = "run_command"; args = @{ CommandLine = "git push origin main" } }
        workspacePaths = @($wsRoot)
    } | ConvertTo-Json -Compress
    $resD = $payloadD | & $psExe -NoProfile -File $verifyScript | ConvertFrom-Json
    Write-Host "Scenario 4D [Destructive command]: Decision = $($resD.decision) (Expected: force_ask)" -ForegroundColor $(if ($resD.decision -eq "force_ask") { "Green" } else { "Red" })

    # 4E: Spec Hash Tampering -> modify docs/01-prd.md and re-test 4B -> expect deny
    Add-Content -Path $sandboxPrd -Value "`nUNAUTHORIZED TAMPERING OF PRD SPEC"
    $resE = $payloadB | & $psExe -NoProfile -File $verifyScript | ConvertFrom-Json
    Write-Host "Scenario 4E [Tampered Specification]: Decision = $($resE.decision) (Expected: deny)" -ForegroundColor $(if ($resE.decision -eq "deny") { "Green" } else { "Red" })
    Write-Host "Scenario 4E Reason: $($resE.reason)" -ForegroundColor Cyan

    if ($resA.decision -ne "allow" -or $resB.decision -ne "allow" -or $resC.decision -ne "ask" -or $resD.decision -ne "force_ask" -or $resE.decision -ne "deny") {
        Write-Error "TEST 4 FAILED: One or more Antigravity hook scenarios returned unexpected decisions."
        exit 1
    }

    Write-Host "`n=== TEST 5: Multi-Tool Bridge, Control-Plane Guard & Fail-Closed Security ===" -ForegroundColor Yellow

    # 5A: Unmapped / unknown mutating tool must fail closed (ask, NEVER allow)
    $payload5A = @{
        toolCall = @{ name = "unknown_mutator_tool"; args = @{ Path = "projects/$testProjName/src/app.ts" } }
        workspacePaths = @($wsRoot)
    } | ConvertTo-Json -Compress
    $res5A = $payload5A | & $psExe -NoProfile -File $verifyScript | ConvertFrom-Json
    Write-Host "Scenario 5A [Unknown unmapped tool]: Decision = $($res5A.decision) (Expected: ask)" -ForegroundColor $(if ($res5A.decision -eq "ask") { "Green" } else { "Red" })
    if ($res5A.decision -ne "ask") { Write-Error "TEST 5A FAILED: Unmapped tool did not fail closed"; exit 1 }

    # 5B: Protected OS control-plane & out-of-workspace targets must block silent edits (ask)
    $outsideTempFile = ([System.IO.Path]::Combine([System.IO.Path]::GetTempPath(), "builder_os_outside_escape_test.txt")).Replace('\', '/')
    $protectedTargets = @(
        ".agents/harness-plan.json",
        ".agents/hooks.json",
        "scripts/verify-approval.ps1",
        "projects/$testProjName/registers/approval-register.json",
        $outsideTempFile
    )
    foreach ($pt in $protectedTargets) {
        $pCtrl = @{
            toolCall = @{ name = "write_file"; args = @{ Path = $pt } }
            workspacePaths = @($wsRoot)
        } | ConvertTo-Json -Compress
        $rCtrl = $pCtrl | & $psExe -NoProfile -File $verifyScript | ConvertFrom-Json
        if ($rCtrl.decision -ne "ask") {
            Write-Error "TEST 5B FAILED: Protected target '$pt' returned '$($rCtrl.decision)' instead of 'ask'"
            exit 1
        }
    }
    Write-Host "Scenario 5B [Control-plane & outside-workspace guard]: All $($protectedTargets.Count) protected targets returned ask" -ForegroundColor Green

    # 5C: Corrupt harness-plan.json must fail closed (ask)
    $tmpCorruptWs = Join-Path ([System.IO.Path]::GetTempPath()) ("gov-corrupt-" + [System.Guid]::NewGuid().ToString().Substring(0,8))
    New-Item -ItemType Directory -Path (Join-Path $tmpCorruptWs ".agents") -Force | Out-Null
    Set-Content -Path (Join-Path $tmpCorruptWs ".agents/harness-plan.json") -Value "{ invalid json" -Encoding UTF8
    try {
        $payload5C = @{
            toolCall = @{ name = "write_file"; args = @{ Path = "projects/$testProjName/docs/drafts/note.md" } }
            workspacePaths = @($tmpCorruptWs)
        } | ConvertTo-Json -Compress
        $res5C = $payload5C | & $psExe -NoProfile -File $verifyScript | ConvertFrom-Json
        Write-Host "Scenario 5C [Corrupt harness-plan.json]: Decision = $($res5C.decision) (Expected: ask)" -ForegroundColor $(if ($res5C.decision -eq "ask") { "Green" } else { "Red" })
        if ($res5C.decision -ne "ask") { Write-Error "TEST 5C FAILED: Corrupt harness-plan.json did not fail closed"; exit 1 }
    } finally {
        Remove-TestSandboxSafely $tmpCorruptWs
    }

    # 5D: Claude Code adapter (tampered Edit -> deny, Bash git push -> ask, valid Write -> allow, mixed MultiEdit -> ask)
    $payload5D1 = @{
        hook_event_name = "PreToolUse"
        tool_name       = "Edit"
        tool_input      = @{ file_path = "projects/$testProjName/src/app.ts" }
        cwd             = $wsRoot
    } | ConvertTo-Json -Depth 5 -Compress
    $res5D1 = $payload5D1 | & $psExe -NoProfile -File $verifyScript | ConvertFrom-Json
    $dec5D1 = $res5D1.hookSpecificOutput.permissionDecision
    Write-Host "Scenario 5D-1 [Claude Code tampered Edit]: permissionDecision = $dec5D1 (Expected: deny)" -ForegroundColor $(if ($dec5D1 -eq "deny") { "Green" } else { "Red" })
    if ($dec5D1 -ne "deny") { Write-Error "TEST 5D-1 FAILED"; exit 1 }

    $payload5D2 = @{
        hook_event_name = "PreToolUse"
        tool_name       = "Bash"
        tool_input      = @{ command = "git push origin main" }
        cwd             = $wsRoot
    } | ConvertTo-Json -Depth 5 -Compress
    $res5D2 = $payload5D2 | & $psExe -NoProfile -File $verifyScript | ConvertFrom-Json
    $dec5D2 = $res5D2.hookSpecificOutput.permissionDecision
    Write-Host "Scenario 5D-2 [Claude Code Bash git push escalation]: permissionDecision = $dec5D2 (Expected: ask)" -ForegroundColor $(if ($dec5D2 -eq "ask") { "Green" } else { "Red" })
    if ($dec5D2 -ne "ask") { Write-Error "TEST 5D-2 FAILED"; exit 1 }

    # Re-issue token bound to updated PRD for Write & MultiEdit checks
    & $grantScript -Project $testProjName -TaskId "TASK-002" -SpecFile "docs\01-prd.md" -Files @("src\app.ts") | Out-Null
    $payload5D3 = @{
        hook_event_name = "PreToolUse"
        tool_name       = "Write"
        tool_input      = @{ file_path = "projects/$testProjName/src/app.ts" }
        cwd             = $wsRoot
    } | ConvertTo-Json -Depth 5 -Compress
    $res5D3 = $payload5D3 | & $psExe -NoProfile -File $verifyScript | ConvertFrom-Json
    $dec5D3 = $res5D3.hookSpecificOutput.permissionDecision
    Write-Host "Scenario 5D-3 [Claude Code scoped Write]: permissionDecision = $dec5D3 (Expected: allow)" -ForegroundColor $(if ($dec5D3 -eq "allow") { "Green" } else { "Red" })
    if ($dec5D3 -ne "allow") { Write-Error "TEST 5D-3 FAILED"; exit 1 }

    $payload5D4 = @{
        hook_event_name = "PreToolUse"
        tool_name       = "MultiEdit"
        tool_input      = @{
            edits = @(
                @{ file_path = "projects/$testProjName/src/app.ts" },
                @{ file_path = "projects/$testProjName/src/unauthorized.ts" }
            )
        }
        cwd             = $wsRoot
    } | ConvertTo-Json -Depth 6 -Compress
    $res5D4 = $payload5D4 | & $psExe -NoProfile -File $verifyScript | ConvertFrom-Json
    $dec5D4 = $res5D4.hookSpecificOutput.permissionDecision
    Write-Host "Scenario 5D-4 [Claude Code mixed MultiEdit]: permissionDecision = $dec5D4 (Expected: ask)" -ForegroundColor $(if ($dec5D4 -eq "ask") { "Green" } else { "Red" })
    if ($dec5D4 -ne "ask") { Write-Error "TEST 5D-4 FAILED"; exit 1 }

    # 5E: Cross-OS Gate 4 POSIX destructive command + LF POSIX hook shim verification
    $payload5E = @{
        toolCall = @{ name = "run_command"; args = @{ CommandLine = "rm -rf /tmp/sensitive" } }
        workspacePaths = @($wsRoot)
    } | ConvertTo-Json -Compress
    $res5E = $payload5E | & $psExe -NoProfile -File $verifyScript | ConvertFrom-Json
    Write-Host "Scenario 5E [POSIX destructive rm -rf]: Decision = $($res5E.decision) (Expected: force_ask)" -ForegroundColor $(if ($res5E.decision -eq "force_ask") { "Green" } else { "Red" })
    if ($res5E.decision -ne "force_ask") { Write-Error "TEST 5E FAILED"; exit 1 }

    $shimPath = Join-Path $PSScriptRoot "invoke-hook.sh"
    if (-not (Test-Path -LiteralPath $shimPath)) { Write-Error "TEST 5E FAILED: scripts/invoke-hook.sh missing"; exit 1 }
    $shimBytes = [System.IO.File]::ReadAllBytes($shimPath)
    if ($shimBytes -contains 13) { Write-Error "TEST 5E FAILED: scripts/invoke-hook.sh contains CR characters (must be strict LF)"; exit 1 }
    Write-Host "Scenario 5E [Cross-OS shim invoke-hook.sh]: Present, strict LF, runtime='$psExe'" -ForegroundColor Green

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
