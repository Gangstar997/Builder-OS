# scripts/test-workflows.ps1
# Comprehensive automated test suite for /export, /import, /delete, and /study workflows.
# 100% Isolated & Deterministic: Operates strictly with self-contained test fixtures.
# Guaranteed Zero-Residue Cleanup: Uses try / finally blocks to ensure no leftover artifacts.

$wsRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot "harness-lib.ps1")
$psExe = Get-PowerShellExecutable
$exportScript = Join-Path $PSScriptRoot "export-project.ps1"
$importScript = Join-Path $PSScriptRoot "import-project.ps1"
$deleteScript = Join-Path $PSScriptRoot "delete-project.ps1"
$studyScript = Join-Path $PSScriptRoot "study-project.ps1"
$statusScript = Join-Path $PSScriptRoot "status-project.ps1"
$switchScript = Join-Path $PSScriptRoot "switch-project.ps1"
$newProjectScript = Join-Path $PSScriptRoot "new-project.ps1"
$verifyHashScript = Join-Path $PSScriptRoot "verify-hash.ps1"
$auditLog = Join-Path $wsRoot "audit/audit-log.jsonl"
$contextFile = Join-Path $wsRoot ".agents/active-context.json"
$originalContext = if (Test-Path $contextFile) { Get-Content $contextFile -Raw } else { $null }

$passes = 0
$total = 17

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "STARTING WORKFLOW VERIFICATION TEST SUITE (ISOLATED MODE)" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

# Robust helper for recursive zero-residue removal on Windows
function Remove-DirectorySafely([string]$targetPath) {
    if (Test-Path $targetPath) {
        Get-ChildItem -Path $targetPath -Recurse -Force -ErrorAction SilentlyContinue | ForEach-Object {
            if ($_.Attributes -band [System.IO.FileAttributes]::ReadOnly) {
                $_.Attributes = $_.Attributes -bxor [System.IO.FileAttributes]::ReadOnly
            }
        }
        for ($i = 0; $i -lt 3; $i++) {
            try {
                [System.IO.Directory]::Delete($targetPath, [bool]1)
                if (-not (Test-Path $targetPath)) { return }
            } catch {
                try { Remove-Item -LiteralPath $targetPath -Recurse -Force -ErrorAction SilentlyContinue } catch {}
                Start-Sleep -Milliseconds 150
            }
        }
    }
}

# Dedicated test project names with prefix _test_ to prevent any collision with user projects
$fixtureName       = "_test_wf_fixture"
$dummyName         = "_test_wf_dummy"
$roundtripName     = "_test_wf_roundtrip"
$dummyExtName      = "_test_wf_dummy_ext"
$tamperProjectName = "_test_wf_tamper"

$fixtureDir        = Join-Path (Join-Path $wsRoot "projects") $fixtureName
$dummyDir          = Join-Path (Join-Path $wsRoot "projects") $dummyName
$roundtripTarget   = Join-Path (Join-Path $wsRoot "projects") $roundtripName
$dummyExtDir       = Join-Path (Join-Path $wsRoot "projects") $dummyExtName
$tamperProjectDir  = Join-Path (Join-Path $wsRoot "projects") $tamperProjectName

$trackedTempFolders = [System.Collections.Generic.List[string]]::new()

try {
    # -------------------------------------------------------------
    # SETUP: Create Isolated Self-Contained Test Fixture
    # -------------------------------------------------------------
    Write-Host "`n--- Initializing Isolated Test Fixture ($fixtureName) ---" -ForegroundColor Cyan
    Remove-DirectorySafely $fixtureDir
    & $newProjectScript -Name $fixtureName | Out-Null

    # Add mock package.json, source files, and unit tests
    Set-Content -Path (Join-Path $fixtureDir "package.json") -Value '{"name":"test-wf-fixture","version":"1.0.0"}'
    Set-Content -Path (Join-Path $fixtureDir "src/app.js") -Value 'console.log("fixture app");'
    Set-Content -Path (Join-Path $fixtureDir "tests/app.test.js") -Value 'console.log("fixture test");'

    # Lock a standard specification in spec-register.json
    $prdPath = Join-Path $fixtureDir "docs/01-prd.md"
    $prdHash = & $verifyHashScript -FilePath $prdPath
    $specRegFile = Join-Path $fixtureDir "registers/spec-register.json"
    $specReg = @(
        [PSCustomObject]@{
            specPath = "docs/01-prd.md"
            documentSha256 = $prdHash
            status = "LOCKED"
            lockedBy = "ProjectOwner"
            version = "1.0.0"
            lockedAtUtc = (Get-Date).ToUniversalTime().ToString("o")
            appliedDeltas = @()
        }
    )
    Set-Content -Path $specRegFile -Value ($specReg | ConvertTo-Json -Depth 5)

    # Set project stage to RELEASE with completed task
    $projRegFile = Join-Path $fixtureDir "registers/project-register.json"
    $projReg = [PSCustomObject]@{
        projectId = $fixtureName
        name = $fixtureName
        version = "1.0.0"
        stage = "RELEASE"
        status = "ACTIVE"
        tasksCompleted = 1
        tasksTotal = 1
    }
    Set-Content -Path $projRegFile -Value ($projReg | ConvertTo-Json)

    $taskRegFile = Join-Path $fixtureDir "registers/task-register.json"
    $taskReg = @(
        [PSCustomObject]@{
            id = "TASK-001"
            title = "Fixture Task"
            status = "COMPLETED"
        }
    )
    Set-Content -Path $taskRegFile -Value ($taskReg | ConvertTo-Json)

    Write-Host "Test Fixture '$fixtureName' successfully initialized." -ForegroundColor Green

    # -------------------------------------------------------------
    # TEST 1: /export Auto-Detection & Destination Handling
    # -------------------------------------------------------------
    Write-Host "`n=== TEST 1: export-project.ps1 Auto-Detection ===" -ForegroundColor Yellow
    $tempExportBase = Join-Path ([System.IO.Path]::GetTempPath()) ("export-test-" + [System.Guid]::NewGuid().ToString().Substring(0,8))
    $trackedTempFolders.Add($tempExportBase)

    try {
        # With no name parameter, export-project.ps1 auto-detects the latest project ($fixtureName)
        & $exportScript -Destination $tempExportBase -Force
        $exportedAutoTarget = Join-Path $tempExportBase $fixtureName
        if (Test-Path $exportedAutoTarget) {
            Write-Host "TEST 1 PASSED: Successfully auto-detected fixture project and exported to $exportedAutoTarget" -ForegroundColor Green
            $passes++
        } else {
            Write-Host "TEST 1 FAILED: Exported directory not found ($exportedAutoTarget)" -ForegroundColor Red
        }
    } catch {
        Write-Host "TEST 1 FAILED: $($_.Exception.Message)" -ForegroundColor Red
    }

    # -------------------------------------------------------------
    # TEST 2: /export Separated Structure & Manifest Preservation
    # -------------------------------------------------------------
    Write-Host "`n=== TEST 2: export-project.ps1 Separated Structure (release/ & OS bundle) ===" -ForegroundColor Yellow
    & $exportScript -Name $fixtureName -Destination $tempExportBase -Force | Out-Null
    $exportedTarget = Join-Path $tempExportBase $fixtureName

    $releaseDir = Join-Path $exportedTarget "release"
    $osBundleDir = Join-Path $exportedTarget $fixtureName
    $rootManifest = Join-Path $exportedTarget "export-manifest.json"
    $rootReadme = Join-Path $exportedTarget "README.md"

    $hasReleaseDir = Test-Path $releaseDir
    $hasOsBundleDir = Test-Path $osBundleDir
    $hasRootManifest = Test-Path $rootManifest
    $hasRootReadme = Test-Path $rootReadme

    # Check release/ contains code and ZERO OS governance files
    $releaseRequired = @("src", "tests", "package.json")
    $releaseForbidden = @("docs", "registers", "audit", ".agents", "AGENTS.md", ".git", "node_modules", "export-manifest.json")
    $releaseOk = $true
    foreach ($req in $releaseRequired) {
        if (-not (Test-Path (Join-Path $releaseDir $req))) {
            Write-Host "Missing required code item in release/: $req" -ForegroundColor Red
            $releaseOk = $false
        }
    }
    foreach ($forbid in $releaseForbidden) {
        if (Test-Path (Join-Path $releaseDir $forbid)) {
            Write-Host "Found forbidden OS/host item in release/: $forbid" -ForegroundColor Red
            $releaseOk = $false
        }
    }

    # Check OS bundle contains docs, registers, and manifest with zero host artifacts
    $osRequired = @("docs", "registers", "export-manifest.json")
    $osForbidden = @(".git", "node_modules")
    $osOk = $true
    foreach ($req in $osRequired) {
        if (-not (Test-Path (Join-Path $osBundleDir $req))) {
            Write-Host "Missing required OS item in $fixtureName/: $req" -ForegroundColor Red
            $osOk = $false
        }
    }
    foreach ($forbid in $osForbidden) {
        if (Test-Path (Join-Path $osBundleDir $forbid)) {
            Write-Host "Found forbidden host item in $fixtureName/: $forbid" -ForegroundColor Red
            $osOk = $false
        }
    }

    $manifestValid = $false
    if ($hasRootManifest) {
        try {
            $m = Get-Content -Path $rootManifest -Raw | ConvertFrom-Json
            if ($m.projectName -eq $fixtureName -and $m.lockedSpecHashes -and $m.bundleStructure.hostingCode -eq "release") {
                $manifestValid = $true
            }
        } catch {}
    }

    $readmeValid = $false
    if ($hasRootReadme) {
        $rmContent = Get-Content -Path $rootReadme -Raw
        if ($rmContent -match "release/" -and $rmContent -match $fixtureName) {
            $readmeValid = $true
        }
    }

    if ($hasReleaseDir -and $hasOsBundleDir -and $releaseOk -and $osOk -and $manifestValid -and $readmeValid) {
        Write-Host "TEST 2 PASSED: Separated export structure verified (clean release/, OS $fixtureName/, README.md, manifest)" -ForegroundColor Green
        $passes++
    } else {
        Write-Host "TEST 2 FAILED: hasRelease=$hasReleaseDir, hasOs=$hasOsBundleDir, releaseOk=$releaseOk, osOk=$osOk, manifestValid=$manifestValid, readmeValid=$readmeValid" -ForegroundColor Red
    }

    # -------------------------------------------------------------
    # TEST 3: /export Destination Inside Source Rejection Guard
    # -------------------------------------------------------------
    Write-Host "`n=== TEST 3: export-project.ps1 Inside-Source Guard ===" -ForegroundColor Yellow
    $insidePath = Join-Path $fixtureDir "sub-export"
    $guardTriggered = $false

    try {
        $output = & $exportScript -Name $fixtureName -Destination $insidePath -Force 2>&1
        if ($LASTEXITCODE -ne 0 -or "$output" -match "Security Violation") {
            $guardTriggered = $true
        }
    } catch {
        $guardTriggered = $true
    }

    if ($guardTriggered) {
        Write-Host "TEST 3 PASSED: Export destination inside source directory correctly rejected" -ForegroundColor Green
        $passes++
    } else {
        Write-Host "TEST 3 FAILED: Inside-source destination was not rejected" -ForegroundColor Red
    }

    # -------------------------------------------------------------
    # TEST 4: /delete Path Traversal Rejection Guard
    # -------------------------------------------------------------
    Write-Host "`n=== TEST 4: delete-project.ps1 Path Traversal Rejection ===" -ForegroundColor Yellow
    $traversalBlocked = $false

    try {
        $out1 = & $deleteScript -Name "../$fixtureName" -Force 2>&1
        $out2 = & $deleteScript -Name ".." -Force 2>&1
        if ("$out1 $out2" -match "Security Violation") {
            $traversalBlocked = $true
        }
    } catch {
        $traversalBlocked = $true
    }

    if ($traversalBlocked) {
        Write-Host "TEST 4 PASSED: Path traversal attack vectors safely rejected" -ForegroundColor Green
        $passes++
    } else {
        Write-Host "TEST 4 FAILED: Path traversal was not rejected" -ForegroundColor Red
    }

    # -------------------------------------------------------------
    # TEST 5: /delete Complete Lifecycle (Create -> Delete)
    # -------------------------------------------------------------
    Write-Host "`n=== TEST 5: delete-project.ps1 Lifecycle (Scaffold -> Delete) ===" -ForegroundColor Yellow
    Remove-DirectorySafely $dummyDir
    & $newProjectScript -Name $dummyName | Out-Null
    $created = Test-Path $dummyDir

    & $deleteScript -Name $dummyName -Force | Out-Null
    $deleted = -not (Test-Path $dummyDir)

    if ($created -and $deleted) {
        Write-Host "TEST 5 PASSED: Project '$dummyName' created and cleanly deleted" -ForegroundColor Green
        $passes++
    } else {
        Write-Host "TEST 5 FAILED: Created=$created, Deleted=$deleted" -ForegroundColor Red
    }

    # -------------------------------------------------------------
    # TEST 6: /import Invalid Source Rejection Guard
    # -------------------------------------------------------------
    Write-Host "`n=== TEST 6: import-project.ps1 Invalid Source Guard ===" -ForegroundColor Yellow
    $invalidFolder = Join-Path ([System.IO.Path]::GetTempPath()) ("invalid-proj-" + [System.Guid]::NewGuid().ToString().Substring(0,8))
    $trackedTempFolders.Add($invalidFolder)
    New-Item -ItemType Directory -Path $invalidFolder -Force | Out-Null
    $importRejected = $false

    try {
        $impOut = & $importScript -Source $invalidFolder -Force 2>&1
        if ($LASTEXITCODE -ne 0 -or "$impOut" -match "Invalid Project") {
            $importRejected = $true
        }
    } catch {
        $importRejected = $true
    }

    if ($importRejected) {
        Write-Host "TEST 6 PASSED: Invalid source folder lacking docs/registers correctly rejected" -ForegroundColor Green
        $passes++
    } else {
        Write-Host "TEST 6 FAILED: Invalid folder was not rejected" -ForegroundColor Red
    }

    # -------------------------------------------------------------
    # TEST 7: /import Full Roundtrip & State Verification
    # -------------------------------------------------------------
    Write-Host "`n=== TEST 7: import-project.ps1 Full Roundtrip Restoration ===" -ForegroundColor Yellow
    Remove-DirectorySafely $roundtripTarget

    try {
        & $importScript -Source $exportedTarget -ProjectName $roundtripName -Force
        $importedCreated = Test-Path $roundtripTarget
        $hasSyncedAgents = Test-Path (Join-Path $roundtripTarget ".agents")
        $hasSyncedAgentsMd = Test-Path (Join-Path $roundtripTarget "AGENTS.md")
        $hasRegisters = Test-Path (Join-Path $roundtripTarget "registers/task-register.json")

        # Clean deletion of test import
        & $deleteScript -Name $roundtripName -Force | Out-Null
        $importedCleaned = -not (Test-Path $roundtripTarget)

        if ($importedCreated -and $hasSyncedAgents -and $hasSyncedAgentsMd -and $hasRegisters -and $importedCleaned) {
            Write-Host "TEST 7 PASSED: Full roundtrip import verified (governance memory restored, rules synced, cleaned)" -ForegroundColor Green
            $passes++
        } else {
            Write-Host "TEST 7 FAILED: importedCreated=$importedCreated, hasSyncedAgents=$hasSyncedAgents, hasRegisters=$hasRegisters" -ForegroundColor Red
        }
    } catch {
        Write-Host "TEST 7 FAILED: $($_.Exception.Message)" -ForegroundColor Red
    }

    # -------------------------------------------------------------
    # TEST 8: /study Native OS Project Verification
    # -------------------------------------------------------------
    Write-Host "`n=== TEST 8: study-project.ps1 Native OS Classification ===" -ForegroundColor Yellow
    try {
        $studyNativeJson = & $studyScript -Name $fixtureName -Json | ConvertFrom-Json
        if ($studyNativeJson.Classification -eq "NATIVE_OS_PROJECT" -and 
            $studyNativeJson.IsNativeOs -eq $true -and 
            $studyNativeJson.GateStatus -eq "READY_FOR_WORK" -and 
            $studyNativeJson.SpecDrift -eq $false) {
            Write-Host "TEST 8 PASSED: Native OS project classified accurately with verified specs and zero drift" -ForegroundColor Green
            $passes++
        } else {
            Write-Host "TEST 8 FAILED: Classification=$($studyNativeJson.Classification), GateStatus=$($studyNativeJson.GateStatus), SpecDrift=$($studyNativeJson.SpecDrift)" -ForegroundColor Red
        }
    } catch {
        Write-Host "TEST 8 FAILED: $($_.Exception.Message)" -ForegroundColor Red
    }

    # -------------------------------------------------------------
    # TEST 9: External Project Gate 0 & Full OS Skeleton Bootstrapping
    # -------------------------------------------------------------
    Write-Host "`n=== TEST 9: External Project Gate 0 & OS Skeleton Bootstrapping ===" -ForegroundColor Yellow
    Remove-DirectorySafely $dummyExtDir

    try {
        # 1. Create bare external project
        New-Item -ItemType Directory -Path (Join-Path $dummyExtDir "src") -Force | Out-Null
        $originalCode = "console.log('unique legacy application logic');"
        Set-Content -Path (Join-Path $dummyExtDir "src/app.js") -Value $originalCode
        Set-Content -Path (Join-Path $dummyExtDir "package.json") -Value '{"name":"dummy-ext","version":"1.0.0"}'

        # 2. Verify Gate 0 Enforcement
        $studyExtJson = & $studyScript -Name $dummyExtName -Json | ConvertFrom-Json
        $gateEnforced = ($studyExtJson.Classification -eq "EXTERNAL_OR_INCOMPLETE" -and $studyExtJson.GateStatus -eq "STUDY_PERMISSION_REQUIRED")

        # 3. Verify Template has all 5 required registers
        $templateDir = Join-Path $wsRoot "templates/standard-project"
        $templateHasAllRegs = (Test-Path (Join-Path $templateDir "registers/spec-register.json")) -and
                              (Test-Path (Join-Path $templateDir "registers/project-register.json")) -and
                              (Test-Path (Join-Path $templateDir "registers/task-register.json")) -and
                              (Test-Path (Join-Path $templateDir "registers/approval-register.json")) -and
                              (Test-Path (Join-Path $templateDir "registers/decision-register.json"))

        # 4. Execute Bootstrap
        & $studyScript -Name $dummyExtName -Bootstrap | Out-Null

        # 5. Verify Bootstrapped Governance Assets
        $hasAll5Registers = (Test-Path (Join-Path $dummyExtDir "registers/spec-register.json")) -and
                            (Test-Path (Join-Path $dummyExtDir "registers/project-register.json")) -and
                            (Test-Path (Join-Path $dummyExtDir "registers/task-register.json")) -and
                            (Test-Path (Join-Path $dummyExtDir "registers/approval-register.json")) -and
                            (Test-Path (Join-Path $dummyExtDir "registers/decision-register.json"))

        $hasDocsScaffolding = (Test-Path (Join-Path $dummyExtDir "docs/drafts")) -and
                              (Test-Path (Join-Path $dummyExtDir "docs/adr")) -and
                              (Test-Path (Join-Path $dummyExtDir "docs/deltas")) -and
                              (Test-Path (Join-Path $dummyExtDir "docs/00-constitution.md"))

        $hasAuditAndAgents = (Test-Path (Join-Path $dummyExtDir "audit/audit-log.jsonl")) -and
                             (Test-Path (Join-Path $dummyExtDir ".agents/rules.json")) -and
                             (Test-Path (Join-Path $dummyExtDir "AGENTS.md")) -and
                             (Test-Path (Join-Path $dummyExtDir "README.md"))

        # 6. Verify Existing Source Code was NOT Overwritten
        $currentCode = Get-Content (Join-Path $dummyExtDir "src/app.js") -Raw
        $codePreserved = ($currentCode.Trim() -eq $originalCode.Trim())

        # 7. Clean up dummy folder
        Remove-DirectorySafely $dummyExtDir
        $cleaned = -not (Test-Path $dummyExtDir)

        if ($gateEnforced -and $templateHasAllRegs -and $hasAll5Registers -and $hasDocsScaffolding -and $hasAuditAndAgents -and $codePreserved -and $cleaned) {
            Write-Host "TEST 9 PASSED: Gate 0 enforced, template verified, OS skeleton bootstrapped with zero source overwrite" -ForegroundColor Green
            $passes++
        } else {
            Write-Host "TEST 9 FAILED: gateEnforced=$gateEnforced, templateHasRegs=$templateHasAllRegs, hasAllRegs=$hasAll5Registers, codePreserved=$codePreserved" -ForegroundColor Red
        }
    } catch {
        Remove-DirectorySafely $dummyExtDir
        Write-Host "TEST 9 FAILED: $($_.Exception.Message)" -ForegroundColor Red
    }

    # -------------------------------------------------------------
    # TEST 10: Tamper Detection on /import
    # -------------------------------------------------------------
    Write-Host "`n=== TEST 10: /import Tamper & Specification Drift Detection ===" -ForegroundColor Yellow
    $tempTamperBase = Join-Path ([System.IO.Path]::GetTempPath()) ("export-tamper-" + [System.Guid]::NewGuid().ToString().Substring(0,8))
    $trackedTempFolders.Add($tempTamperBase)
    Remove-DirectorySafely $tamperProjectDir

    try {
        # 1. Export clean reference fixture
        & $exportScript -Name $fixtureName -Destination $tempTamperBase -Force | Out-Null
        $exportedCopy = Join-Path $tempTamperBase $fixtureName

        # 2. Tamper with approved specification inside exported copy
        $tamperedSpec = Join-Path (Join-Path $exportedCopy $fixtureName) "docs/01-prd.md"
        if (-not (Test-Path $tamperedSpec)) {
            $tamperedSpec = Join-Path $exportedCopy "docs/01-prd.md"
        }
        Set-Content -Path $tamperedSpec -Value "# Tampered Specification Content - Hash should mismatch"

        # 3. Run import via child powershell process to capture merged host output
        $importOutput = & $psExe -NoProfile -File $importScript -Source $exportedCopy -ProjectName $tamperProjectName -Force 2>&1
        $driftFlagged = ("$importOutput" -match "\[DRIFT\]")

        # Also verify audit log recorded specDrift = true
        $auditLines = Get-Content -Path $auditLog -Tail 10
        $lastImportAudit = $auditLines | Where-Object { $_ -match '"action":"IMPORT_PROJECT"' -and $_ -match $tamperProjectName } | Select-Object -Last 1
        $auditDriftLogged = ($lastImportAudit -match '"specDrift":true')

        # 4. Clean up test project
        if (Test-Path $tamperProjectDir) {
            & $deleteScript -Name $tamperProjectName -Force | Out-Null
        }

        if (($driftFlagged -or $auditDriftLogged) -and (-not (Test-Path $tamperProjectDir))) {
            Write-Host "TEST 10 PASSED: Specification tampering detected and flagged as [DRIFT] immediately on import" -ForegroundColor Green
            $passes++
        } else {
            Write-Host "TEST 10 FAILED: driftFlagged=$driftFlagged, auditDriftLogged=$auditDriftLogged, targetCleaned=$(-not (Test-Path $tamperProjectDir))" -ForegroundColor Red
        }
    } catch {
        Remove-DirectorySafely $tamperProjectDir
        Write-Host "TEST 10 FAILED: $($_.Exception.Message)" -ForegroundColor Red
    }

    # -------------------------------------------------------------
    # TEST 11: Overwrite Protection on /import Without Confirmation
    # -------------------------------------------------------------
    Write-Host "`n=== TEST 11: /import Overwrite Guard Without Confirmation ===" -ForegroundColor Yellow
    $tempOverBase = Join-Path ([System.IO.Path]::GetTempPath()) ("export-over-" + [System.Guid]::NewGuid().ToString().Substring(0,8))
    $trackedTempFolders.Add($tempOverBase)

    try {
        # Export clean project to test source
        & $exportScript -Name $fixtureName -Destination $tempOverBase -Force | Out-Null
        $exportedSource = Join-Path $tempOverBase $fixtureName

        # Record timestamp of existing fixture project register
        $existingReg = Join-Path $fixtureDir "registers/project-register.json"
        $beforeMtime = (Get-Item $existingReg).LastWriteTimeUtc

        # Attempt import targeting existing project with 'NO' confirmation piped via child process
        $abortOutput = Write-Output "NO" | & $psExe -NoProfile -File $importScript -Source $exportedSource -ProjectName $fixtureName 2>&1
        $afterMtime = (Get-Item $existingReg).LastWriteTimeUtc

        $abortedCleanly = ("$abortOutput" -match "Import aborted by user")
        $fileNotOverwritten = ($beforeMtime -eq $afterMtime)

        if ($abortedCleanly -and $fileNotOverwritten) {
            Write-Host "TEST 11 PASSED: Unconfirmed import safely aborted; existing project completely protected" -ForegroundColor Green
            $passes++
        } else {
            Write-Host "TEST 11 FAILED: abortedCleanly=$abortedCleanly, fileNotOverwritten=$fileNotOverwritten" -ForegroundColor Red
        }
    } catch {
        Write-Host "TEST 11 FAILED: $($_.Exception.Message)" -ForegroundColor Red
    }

    # -------------------------------------------------------------
    # TEST 12: Complete Audit Log Integrity Across All Operational Actions
    # -------------------------------------------------------------
    Write-Host "`n=== TEST 12: Audit Log Trail Verification (All Operations) ===" -ForegroundColor Yellow
    if (Test-Path $auditLog) {
        $auditLines = Get-Content -Path $auditLog -Tail 80
        $hasExport    = $auditLines | Where-Object { $_ -match '"action":"EXPORT_PROJECT"' }
        $hasImport    = $auditLines | Where-Object { $_ -match '"action":"IMPORT_PROJECT"' }
        $hasDelete    = $auditLines | Where-Object { $_ -match '"action":"DELETE_PROJECT"' }
        $hasStudy     = $auditLines | Where-Object { $_ -match '"action":"STUDY_PROJECT"' }
        $hasBootstrap = $auditLines | Where-Object { $_ -match '"action":"BOOTSTRAP_PROJECT"' }

        if ($hasExport -and $hasImport -and $hasDelete -and $hasStudy -and $hasBootstrap) {
            Write-Host "TEST 12 PASSED: All 5 operational actions (EXPORT, IMPORT, DELETE, STUDY, BOOTSTRAP) verified in audit log" -ForegroundColor Green
            $passes++
        } else {
            Write-Host "TEST 12 FAILED: Missing actions: export=$([bool]$hasExport), import=$([bool]$hasImport), delete=$([bool]$hasDelete), study=$([bool]$hasStudy), bootstrap=$([bool]$hasBootstrap)" -ForegroundColor Red
        }
    } else {
        Write-Host "TEST 12 FAILED: Audit log file not found ($auditLog)" -ForegroundColor Red
    }

    # -------------------------------------------------------------
    # TEST 13: status-project.ps1 State Reconstruction & Recovery Guidance
    # -------------------------------------------------------------
    Write-Host "`n=== TEST 13: status-project.ps1 State Reconstruction ===" -ForegroundColor Yellow
    try {
        $statusJson = & $statusScript -Name $fixtureName -Json | ConvertFrom-Json
        $nameMatches   = ($statusJson.ProjectName -eq $fixtureName)
        $stageMatches  = ($statusJson.Stage -eq "RELEASE")
        $noDrift       = ($statusJson.SpecDrift -eq $false)
        $tasksCorrect  = ($statusJson.TasksCompleted -eq 1 -and $statusJson.TasksTotal -eq 1)
        $hasGuidance   = (-not [string]::IsNullOrWhiteSpace($statusJson.NextRecommendedStep))

        if ($nameMatches -and $stageMatches -and $noDrift -and $tasksCorrect -and $hasGuidance) {
            Write-Host "TEST 13 PASSED: State reconstructed accurately from disk (stage, tasks, specs, guidance)" -ForegroundColor Green
            $passes++
        } else {
            Write-Host "TEST 13 FAILED: nameMatches=$nameMatches, stageMatches=$stageMatches, noDrift=$noDrift, tasksCorrect=$tasksCorrect" -ForegroundColor Red
        }
    } catch {
        Write-Host "TEST 13 FAILED: $($_.Exception.Message)" -ForegroundColor Red
    }

    # -------------------------------------------------------------
    # TEST 14: switch-project.ps1 Context Switching & Multi-Project Isolation
    # -------------------------------------------------------------
    Write-Host "`n=== TEST 14: switch-project.ps1 Context Switching & Isolation ===" -ForegroundColor Yellow
    try {
        # 1. Switch context to test fixture
        & $switchScript -Name $fixtureName | Out-Null
        $ctx = Get-Content -Path $contextFile -Raw | ConvertFrom-Json
        $switchSucceeded = ($ctx.activeProject -eq $fixtureName)

        # 2. Verify invalid project name is safely rejected
        $invalidSwitchRejected = $false
        try {
            $errOut = & $switchScript -Name "non-existent-proj-xyz" 2>&1
            if ($LASTEXITCODE -ne 0 -or "$errOut" -match "Project not found") {
                $invalidSwitchRejected = $true
            }
        } catch {
            $invalidSwitchRejected = $true
        }

        # 3. Verify /status -All lists projects and marks active
        $allStatusJson = & $statusScript -All -Json | ConvertFrom-Json
        $hasActiveMarked = ($allStatusJson | Where-Object { $_.Active -eq "[ACTIVE]" -and $_.ProjectName -eq $fixtureName })

        if ($switchSucceeded -and $invalidSwitchRejected -and $hasActiveMarked) {
            Write-Host "TEST 14 PASSED: Context switching, invalid rejection, and active project tracking verified" -ForegroundColor Green
            $passes++
        } else {
            Write-Host "TEST 14 FAILED: switchSucceeded=$switchSucceeded, invalidRejected=$invalidSwitchRejected, hasActiveMarked=$([bool]$hasActiveMarked)" -ForegroundColor Red
        }
    } catch {
        Write-Host "TEST 14 FAILED: $($_.Exception.Message)" -ForegroundColor Red
    }

    # -------------------------------------------------------------
    # TEST 15: Fast Read-Only Doc Links, SVG XML & Hygiene Sanity Check
    # -------------------------------------------------------------
    Write-Host "`n=== TEST 15: Read-Only Doc Links, SVG XML & Hygiene Sanity Check ===" -ForegroundColor Yellow
    try {
        $sanityFailures = [System.Collections.Generic.List[string]]::new()

        $isDistributionRepo = Test-Path -LiteralPath (Join-Path $wsRoot "LICENSE")
        $releaseOnlyTargets = @("LICENSE", "CONTRIBUTING.md", "CHANGELOG.md", ".github")

        foreach ($relDoc in @("README.md", "docs/ARCHITECTURE.md")) {
            $docPath = Join-Path $wsRoot $relDoc
            if (-not (Test-Path -LiteralPath $docPath)) { continue }

            $docDir = Split-Path -Parent $docPath
            $rawDoc = Get-Content -LiteralPath $docPath -Raw
            $noCode = [regex]::Replace($rawDoc, '(?s)```.*?```', '')

            $headings = @([regex]::Matches($noCode, '(?m)^#{1,6}\s+(.+)$') | ForEach-Object {
                $h = $_.Groups[1].Value.Trim().ToLower() -replace '<[^>]+>', '' -replace '[^a-z0-9\s\-]', ''
                $h.Trim() -replace ' ', '-'
            })

            # Validate nested badge outer targets first, then strip outer wrappers to avoid duplicate matching
            $badgeMatches = [regex]::Matches($noCode, '\[!\[[^\]]*\]\([^\)]+\)\]\(([^\)]+)\)')
            foreach ($bm in $badgeMatches) {
                $tgt = $bm.Groups[1].Value.Trim()
                if ($tgt -match '^https?://') { continue }
                if ($tgt.StartsWith('#')) {
                    if ($headings -notcontains $tgt.Substring(1)) { $sanityFailures.Add("$relDoc broken anchor $tgt") }
                } else {
                    if (-not $isDistributionRepo -and ($releaseOnlyTargets -contains $tgt)) { continue }
                    $cleanPath = ($tgt -split '#')[0].Replace('\', '/')
                    if (-not (Test-Path -LiteralPath (Join-Path $docDir $cleanPath))) { $sanityFailures.Add("$relDoc missing path $tgt") }
                }
            }
            $plainLinksDoc = [regex]::Replace($noCode, '\[!\[[^\]]*\]\([^\)]+\)\]\([^\)]+\)', '')

            foreach ($lm in [regex]::Matches($plainLinksDoc, '!?\[[^\]]*\]\(([^)]+)\)')) {
                $tgt = $lm.Groups[1].Value.Trim()
                if ($tgt -match '^(https?://|mailto:)') { continue }
                if ($tgt.StartsWith('#')) {
                    if ($headings -notcontains $tgt.Substring(1)) { $sanityFailures.Add("$relDoc broken anchor $tgt") }
                } else {
                    if (-not $isDistributionRepo -and ($releaseOnlyTargets -contains $tgt)) { continue }
                    $cleanPath = ($tgt -split '#')[0].Replace('\', '/')
                    if (-not (Test-Path -LiteralPath (Join-Path $docDir $cleanPath))) { $sanityFailures.Add("$relDoc missing path $tgt") }
                }
            }
        }

        $assetsDir = Join-Path $wsRoot "assets"
        if (Test-Path -LiteralPath $assetsDir) {
            foreach ($svg in @(Get-ChildItem -Path $assetsDir -Filter "*.svg" -File)) {
                try {
                    [xml](Get-Content -LiteralPath $svg.FullName -Raw) | Out-Null
                } catch {
                    $sanityFailures.Add("Invalid SVG XML: $($svg.Name)")
                }
            }
        }

        $forbiddenPattern = ('C:\\Use' + 'rs\\|babu' + 'j|getme' + '1199|super' + 'power|ob' + 'ra|anthr' + 'opic|cur' + 'sor|wind' + 'surf|copi' + 'lot')
        $scanFiles = @(Get-ChildItem -LiteralPath $wsRoot -Recurse -File -Force | Where-Object {
            $relItem = $_.FullName.Replace($wsRoot, '').TrimStart('\', '/').Replace('\', '/')
            ($relItem -notmatch '^(\.git|projects|audit)/') -and ($relItem -notmatch '(^|/)\.git(/|$)') -and ($_.Extension -notmatch '\.(jpg|png)$')
        })
        foreach ($sf in $scanFiles) {
            $hit = Select-String -LiteralPath $sf.FullName -Pattern $forbiddenPattern -CaseSensitive:$false
            if ($hit) {
                $sanityFailures.Add("Forbidden term/path in $($sf.FullName.Replace($wsRoot + '\', '')):$($hit[0].LineNumber)")
            }
        }

        if ($sanityFailures.Count -eq 0) {
            Write-Host "TEST 15 PASSED: Doc links/anchors, SVG XML, and zero personal/third-party hygiene verified" -ForegroundColor Green
            $passes++
        } else {
            Write-Host "TEST 15 FAILED: $($sanityFailures -join '; ')" -ForegroundColor Red
        }
    } catch {
        Write-Host "TEST 15 FAILED: $($_.Exception.Message)" -ForegroundColor Red
    }

    # -------------------------------------------------------------
    # TEST 16: Multi-Tool Auto-Detection & Data-Driven Setup Generator
    # -------------------------------------------------------------
    Write-Host "`n=== TEST 16: setup-harness.ps1 Auto-Detect & Data-Plan Setup Generation ===" -ForegroundColor Yellow
    $setupScript = Join-Path $PSScriptRoot "setup-harness.ps1"
    $tmpSetupWs = Join-Path ([System.IO.Path]::GetTempPath()) ("harness-setup-" + [System.Guid]::NewGuid().ToString().Substring(0,8))
    $trackedTempFolders.Add($tmpSetupWs)
    try {
        foreach ($mk in @(".claude", ".codex", ".openclaw", ".hermes")) {
            New-Item -ItemType Directory -Path (Join-Path $tmpSetupWs $mk) -Force | Out-Null
        }

        $autoRaw = & $psExe -NoProfile -File $setupScript -TargetDir $tmpSetupWs -Tool "auto" -SkipCliLookup -Json
        $autoObj = $autoRaw | ConvertFrom-Json
        $detectedIds = @($autoObj.detectedHarnesses | ForEach-Object { $_.id })

        $hasClaudeMd     = Test-Path (Join-Path $tmpSetupWs "CLAUDE.md")
        $hasClaudeHooks  = Test-Path (Join-Path $tmpSetupWs ".claude/settings.json")
        $hasClaudeCmd    = Test-Path (Join-Path $tmpSetupWs ".claude/commands/builder-os.md")
        $hasCodexBridge  = Test-Path (Join-Path $tmpSetupWs ".codex/builder-os-bridge.json")
        $hasOpenclawRule = Test-Path (Join-Path $tmpSetupWs ".openclaw/BUILDER_OS_RULES.md")
        $hasHermesRule   = Test-Path (Join-Path $tmpSetupWs ".hermes/BUILDER_OS_RULES.md")

        $claudeSettings = Get-Content (Join-Path $tmpSetupWs ".claude/settings.json") -Raw | ConvertFrom-Json
        $codexBridge    = Get-Content (Join-Path $tmpSetupWs ".codex/builder-os-bridge.json") -Raw | ConvertFrom-Json
        $openclawText   = Get-Content (Join-Path $tmpSetupWs ".openclaw/BUILDER_OS_RULES.md") -Raw

        & $psExe -NoProfile -File $setupScript -TargetDir $tmpSetupWs -Tool "custom" -CustomName "future-agent" -SkipCliLookup -Json | Out-Null
        $hasCustomRule  = Test-Path (Join-Path $tmpSetupWs ".future-agent/BUILDER_OS_RULES.md")

        # Verify POSIX hook command generation explicitly (-TargetOS posix)
        $tmpPosixWs = Join-Path ([System.IO.Path]::GetTempPath()) ("harness-posix-" + [System.Guid]::NewGuid().ToString().Substring(0,8))
        $trackedTempFolders.Add($tmpPosixWs)
        & $psExe -NoProfile -File $setupScript -TargetDir $tmpPosixWs -Tool "claude-code" -TargetOS "posix" -SkipCliLookup -Json | Out-Null
        $posixSettings = Get-Content (Join-Path $tmpPosixWs ".claude/settings.json") -Raw | ConvertFrom-Json
        $posixCmdOk = ($posixSettings.hooks.PreToolUse[0].hooks[0].command -match 'scripts/invoke-hook\.sh" verify-approval\.ps1$') -and
                      ($posixSettings.hooks.PreToolUse[0].hooks[0].command -notmatch 'powershell\.exe')

        if (($detectedIds -contains "claude-code") -and ($detectedIds -contains "codex") -and
            ($detectedIds -contains "openclaw") -and ($detectedIds -contains "hermes") -and
            $hasClaudeMd -and $hasClaudeHooks -and $hasClaudeCmd -and $hasCodexBridge -and $hasOpenclawRule -and $hasHermesRule -and $hasCustomRule -and
            $claudeSettings.hooks.PreToolUse -and $claudeSettings.hooks.PostToolUse -and
            ($codexBridge.preToolBlocking -eq $false) -and ($openclawText -match "rule-only") -and $posixCmdOk) {
            Write-Host "TEST 16 PASSED: Auto-detect, data-plan generation, custom fallback, POSIX shim, and honest modes verified" -ForegroundColor Green
            $passes++
        } else {
            Write-Host "TEST 16 FAILED: Missing expected detection, POSIX command ($posixCmdOk), or generated setup artifacts" -ForegroundColor Red
        }
    } catch {
        Write-Host "TEST 16 FAILED: $($_.Exception.Message)" -ForegroundColor Red
    }

    # -------------------------------------------------------------
    # TEST 17: Multi-Tool Export Cleanliness & Untrusted Hook Isolation
    # -------------------------------------------------------------
    Write-Host "`n=== TEST 17: Multi-Tool Export Cleanliness, Import Guard & /study Hook Warning ===" -ForegroundColor Yellow
    $untrustedProjName = "_test_wf_untrusted"
    $untrustedProjDir = Join-Path (Join-Path $wsRoot "projects") $untrustedProjName
    try {
        # Inject harness files into fixture project, export cleanly, then clean fixture
        Set-Content -Path (Join-Path $fixtureDir "CLAUDE.md") -Value "# injected claude rules" -Encoding UTF8
        New-Item -ItemType Directory -Path (Join-Path $fixtureDir ".claude") -Force | Out-Null
        Set-Content -Path (Join-Path $fixtureDir ".claude/settings.json") -Value "{`"hooks`":{}}" -Encoding UTF8
        New-Item -ItemType Directory -Path (Join-Path $fixtureDir ".codex") -Force | Out-Null
        Set-Content -Path (Join-Path $fixtureDir ".codex/builder-os-bridge.json") -Value "{}" -Encoding UTF8

        $multiExportBase = Join-Path ([System.IO.Path]::GetTempPath()) ("export-multi-" + [System.Guid]::NewGuid().ToString().Substring(0,8))
        $trackedTempFolders.Add($multiExportBase)
        & $exportScript -Name $fixtureName -Destination $multiExportBase -Force | Out-Null
        $multiRelease = Join-Path (Join-Path $multiExportBase $fixtureName) "release"

        $leakedToRelease = $false
        foreach ($bad in @("CLAUDE.md", ".claude", ".codex", ".openclaw", ".hermes", ".agents", "AGENTS.md")) {
            if (Test-Path (Join-Path $multiRelease $bad)) { $leakedToRelease = $true }
        }

        # Import into _test_wf_untrusted and confirm untrusted CLAUDE.md / .claude / .codex were stripped
        & $importScript -Source (Join-Path $multiExportBase $fixtureName) -ProjectName $untrustedProjName -Force | Out-Null
        $copiedUntrusted = (Test-Path (Join-Path $untrustedProjDir "CLAUDE.md")) -or
                           (Test-Path (Join-Path $untrustedProjDir ".claude")) -or
                           (Test-Path (Join-Path $untrustedProjDir ".codex"))

        # Check /study untrusted external hook warning
        New-Item -ItemType Directory -Path (Join-Path $dummyExtDir ".claude") -Force | Out-Null
        Set-Content -Path (Join-Path $dummyExtDir ".claude/settings.json") -Value "{`"hooks`":{}}" -Encoding UTF8
        $studyWarnJson = & $studyScript -Name "_test_wf_dummy_ext" -Json | ConvertFrom-Json
        $hasHookWarn = ($studyWarnJson.UntrustedHooks -contains ".claude/settings.json") -and
                       (($studyWarnJson.IdentifiedRisks -join " ") -match "\[UNTRUSTED_HOOKS_IGNORED\]")

        Remove-DirectorySafely $untrustedProjDir
        if (-not $leakedToRelease -and -not $copiedUntrusted -and $hasHookWarn) {
            Write-Host "TEST 17 PASSED: Multi-tool artifacts stripped from release/ and untrusted source hooks isolated on /import & /study" -ForegroundColor Green
            $passes++
        } else {
            Write-Host "TEST 17 FAILED: leaked=$leakedToRelease copiedUntrusted=$copiedUntrusted hasHookWarn=$hasHookWarn" -ForegroundColor Red
        }
    } catch {
        Remove-DirectorySafely $untrustedProjDir
        Write-Host "TEST 17 FAILED: $($_.Exception.Message)" -ForegroundColor Red
    }

} finally {
    # -------------------------------------------------------------
    # GUARANTEED ZERO-RESIDUE CLEANUP BLOCK
    # -------------------------------------------------------------
    Write-Host "`n--- Executing Guaranteed Zero-Residue Cleanup ---" -ForegroundColor Cyan
    Remove-DirectorySafely $fixtureDir
    Remove-DirectorySafely $dummyDir
    Remove-DirectorySafely $roundtripTarget
    Remove-DirectorySafely $dummyExtDir
    Remove-DirectorySafely $tamperProjectDir

    foreach ($tempFolder in $trackedTempFolders) {
        Remove-DirectorySafely $tempFolder
    }

    # Restore pre-test active context
    if ($originalContext) {
        Set-Content -Path $contextFile -Value $originalContext -NoNewline
    }
}

# Final verification that no _test_* residue remains in projects/
$remainingTestDirs = Get-ChildItem -Path (Join-Path $wsRoot "projects") -Directory -Filter "_test_*"
if ($remainingTestDirs.Count -eq 0) {
    Write-Host "Zero-residue verification confirmed: No test directories remain in projects/." -ForegroundColor Green
} else {
    Write-Error "CRITICAL HYGIENE FAILURE: Orphaned test directories found in projects/: $(($remainingTestDirs | Select-Object -ExpandProperty Name) -join ', ')"
    exit 1
}

# -------------------------------------------------------------
# SUMMARY
# -------------------------------------------------------------
Write-Host "`n==========================================================" -ForegroundColor Cyan
Write-Host "WORKFLOW TEST SUMMARY: $passes / $total TESTS PASSED" -ForegroundColor $(if ($passes -eq $total) { "Green" } else { "Red" })
Write-Host "==========================================================" -ForegroundColor Cyan

if ($passes -ne $total) {
    exit 1
}
exit 0
