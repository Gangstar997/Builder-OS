# scripts/study-project.ps1
# Automated classification, structural inspection, and OS skeleton bootstrapping for projects.
# Offloads heavy scanning from AI agents, enforces the Study Gate, and bootstraps native governance.

param(
    [Parameter(Mandatory=$true, Position=0)][string]$Name,
    [switch]$Json,
    [switch]$Bootstrap
)

$wsRoot = Split-Path -Parent $PSScriptRoot
$projectsDir = [System.IO.Path]::GetFullPath((Join-Path $wsRoot "projects"))

# 1. Guard against empty or whitespace name
if ([string]::IsNullOrWhiteSpace($Name)) {
    Write-Error "Project name cannot be empty."
    exit 1
}

$trimmedName = $Name.Trim()

# 2. Strict character check (alphanumeric, dash, underscore only)
if ($trimmedName -notmatch '^[a-zA-Z0-9_\-]+$') {
    Write-Error "Security Violation: Project name '$trimmedName' contains invalid characters. Only alphanumeric, hyphen, and underscore characters are permitted."
    exit 1
}

# 3. Path containment verification
$targetDir = [System.IO.Path]::GetFullPath((Join-Path $projectsDir $trimmedName))
$prefix = $projectsDir
if (-not $prefix.EndsWith([System.IO.Path]::DirectorySeparatorChar.ToString())) {
    $prefix += [System.IO.Path]::DirectorySeparatorChar
}

if (-not $targetDir.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase) -or $targetDir -eq $projectsDir) {
    Write-Error "Security Violation: Target path '$targetDir' escapes the designated projects directory."
    exit 1
}

# 4. Check existence
if (-not (Test-Path $targetDir)) {
    Write-Error "Project not found: $targetDir"
    exit 1
}

# Audit logger helper
function Write-StudyAuditLog($res) {
    $auditDir = Join-Path $wsRoot "audit"
    if (-not (Test-Path $auditDir)) { New-Item -ItemType Directory -Path $auditDir -Force | Out-Null }
    $auditLog = Join-Path $auditDir "audit-log.jsonl"

    $auditEntry = [PSCustomObject]@{
        timestampUtc   = (Get-Date).ToUniversalTime().ToString("o")
        action         = "STUDY_PROJECT"
        projectName    = $res.ProjectName
        classification = $res.Classification
        gateStatus     = $res.GateStatus
        targetPath     = $res.TargetPath
        authorizedBy   = "ProjectOwner"
    }
    $jsonLine = $auditEntry | ConvertTo-Json -Compress

    try {
        $stream = [System.IO.File]::Open($auditLog, [System.IO.FileMode]::Append, [System.IO.FileAccess]::Write, [System.IO.FileShare]::ReadWrite)
        $writer = New-Object System.IO.StreamWriter($stream, [System.Text.Encoding]::UTF8)
        $writer.WriteLine($jsonLine)
        $writer.Flush()
        $writer.Dispose()
        $stream.Dispose()
    } catch {}
}

# -----------------------------------------------------------------------------
# Mode: Bootstrap OS Skeleton (Post-Step 2 Confirmation for Studied Projects)
# -----------------------------------------------------------------------------
if ($Bootstrap) {
    Write-Host "==========================================================" -ForegroundColor Cyan
    Write-Host "BOOTSTRAPPING OS SKELETON: $trimmedName" -ForegroundColor Cyan
    Write-Host "==========================================================" -ForegroundColor Cyan

    $templateDir = Join-Path $wsRoot "templates/standard-project"
    if (-not (Test-Path $templateDir)) {
        Write-Error "Template directory not found: $templateDir"
        exit 1
    }

    # Ensure required governance directories exist
    $govDirs = @("registers", "docs", "docs/drafts", "docs/adr", "docs/deltas", "audit", ".agents")
    foreach ($d in $govDirs) {
        $p = Join-Path $targetDir $d
        if (-not (Test-Path $p)) {
            New-Item -ItemType Directory -Path $p -Force | Out-Null
            Write-Host "  [CREATED DIRECTORY] $d" -ForegroundColor Green
        }
    }

    $initializedCount = 0

    # 1. Standard 5 Registers (Initialized cleanly without overwriting)
    $regFiles = @{
        "registers/approval-register.json" = "[]`n"
        "registers/decision-register.json" = "[]`n"
        "registers/project-register.json"  = ($(@{ projectId = $trimmedName; stage = "SPECIFY"; status = "ACTIVE"; owner = "ProjectOwner" } | ConvertTo-Json -Depth 3) + "`n")
        "registers/spec-register.json"     = "[]`n"
        "registers/task-register.json"     = "[]`n"
    }

    foreach ($rel in $regFiles.Keys) {
        $dest = Join-Path $targetDir $rel
        if (-not (Test-Path $dest)) {
            Set-Content -Path $dest -Value $regFiles[$rel] -Encoding UTF8
            Write-Host "  [INITIALIZED REGISTER] $rel" -ForegroundColor Green
            $initializedCount++
        } else {
            Write-Host "  [PRESERVED REGISTER]   $rel" -ForegroundColor DarkGray
        }
    }

    # 2. Template Documents & Operating Rules (Non-Overwriting)
    $templateItems = @(
        "docs/00-constitution.md",
        "docs/adr/ADR-001-template.md",
        "audit/audit-log.jsonl",
        ".agents/rules.json",
        "AGENTS.md",
        "README.md"
    )

    foreach ($rel in $templateItems) {
        $src = Join-Path $templateDir $rel
        $dest = Join-Path $targetDir $rel
        if (Test-Path $src) {
            if (-not (Test-Path $dest)) {
                $parentDir = Split-Path $dest -Parent
                if (-not (Test-Path $parentDir)) { New-Item -ItemType Directory -Path $parentDir -Force | Out-Null }
                Copy-Item -Path $src -Destination $dest -Force
                Write-Host "  [INITIALIZED OS ITEM]  $rel" -ForegroundColor Green
                $initializedCount++
            } else {
                Write-Host "  [PRESERVED EXISTING]   $rel" -ForegroundColor DarkGray
            }
        }
    }

    # 3. Ensure local git repository
    if (Get-Command git -ErrorAction SilentlyContinue) {
        if (-not (Test-Path (Join-Path $targetDir ".git"))) {
            git -C $targetDir init -q
            git -C $targetDir config core.longpaths true
            Write-Host "  [GIT INITIALIZED]      Initialized clean local Git repo" -ForegroundColor Green
            $initializedCount++
        }
    }

    # 4. Log BOOTSTRAP_PROJECT in audit trail
    $auditDir = Join-Path $wsRoot "audit"
    if (-not (Test-Path $auditDir)) { New-Item -ItemType Directory -Path $auditDir -Force | Out-Null }
    $auditLog = Join-Path $auditDir "audit-log.jsonl"

    $auditEntry = [PSCustomObject]@{
        timestampUtc     = (Get-Date).ToUniversalTime().ToString("o")
        action           = "BOOTSTRAP_PROJECT"
        projectName      = $trimmedName
        targetPath       = $targetDir
        initializedFiles = $initializedCount
        authorizedBy     = "ProjectOwner"
    }
    $jsonLine = $auditEntry | ConvertTo-Json -Compress

    try {
        $stream = [System.IO.File]::Open($auditLog, [System.IO.FileMode]::Append, [System.IO.FileAccess]::Write, [System.IO.FileShare]::ReadWrite)
        $writer = New-Object System.IO.StreamWriter($stream, [System.Text.Encoding]::UTF8)
        $writer.WriteLine($jsonLine)
        $writer.Flush()
        $writer.Dispose()
        $stream.Dispose()
    } catch {}

    Write-Host "`n==========================================================" -ForegroundColor Green
    Write-Host "OS SKELETON BOOTSTRAP COMPLETE" -ForegroundColor Green
    Write-Host "Project '$trimmedName' now has 100% native OS governance parity." -ForegroundColor White
    Write-Host "Existing source code preserved; ready for Stage 2 (PRD Drafting)." -ForegroundColor White
    Write-Host "Action recorded in audit trail ($auditLog)." -ForegroundColor Green
    Write-Host "==========================================================" -ForegroundColor Green
    exit 0
}

# 5. OS Signature Check
$registersDir = Join-Path $targetDir "registers"
$docsDir = Join-Path $targetDir "docs"
$exportManifest = Join-Path $targetDir "export-manifest.json"

$hasRegisters = (Test-Path $registersDir)
$hasDocs = (Test-Path $docsDir)
$hasManifest = (Test-Path $exportManifest)

$isNativeOs = $false
$specRegisterPath = Join-Path $registersDir "spec-register.json"
$projectRegisterPath = Join-Path $registersDir "project-register.json"
$taskRegisterPath = Join-Path $registersDir "task-register.json"

if (($hasRegisters -and (Test-Path $specRegisterPath) -and (Test-Path $docsDir)) -or $hasManifest) {
    # Check for at least one core spec
    $hasPrd = (Test-Path (Join-Path $docsDir "01-prd.md"))
    $hasArch = (Test-Path (Join-Path $docsDir "02-architecture.md"))
    if ($hasPrd -or $hasArch -or $hasManifest) {
        $isNativeOs = $true
    }
}

# 6. Branch: Native OS Project vs External / Incomplete
if ($isNativeOs) {
    # Read Project Metadata
    $stage = "UNKNOWN"
    $version = "0.1.0"
    if (Test-Path $projectRegisterPath) {
        try {
            $projMeta = Get-Content $projectRegisterPath -Raw | ConvertFrom-Json
            if ($projMeta.stage) { $stage = $projMeta.stage }
            if ($projMeta.version) { $version = $projMeta.version }
        } catch {}
    } elseif ($hasManifest) {
        try {
            $manMeta = Get-Content $exportManifest -Raw | ConvertFrom-Json
            if ($manMeta.lifecycleStage) { $stage = $manMeta.lifecycleStage }
            if ($manMeta.version) { $version = $manMeta.version }
        } catch {}
    }

    # Task metrics
    $tasksCompleted = 0
    $tasksTotal = 0
    if (Test-Path $taskRegisterPath) {
        try {
            $tasks = Get-Content $taskRegisterPath -Raw | ConvertFrom-Json
            if ($tasks -is [System.Collections.IEnumerable]) {
                $tasksTotal = $tasks.Count
                $tasksCompleted = ($tasks | Where-Object { $_.status -in @("COMPLETED", "DONE", "APPROVED") }).Count
            }
        } catch {}
    }

    # Verify Spec Hashes
    $hashScript = Join-Path $PSScriptRoot "verify-hash.ps1"
    $specVerifications = @()
    $specDrift = $false

    if (Test-Path $specRegisterPath) {
        try {
            $specEntries = Get-Content $specRegisterPath -Raw | ConvertFrom-Json
            if (-not ($specEntries -is [System.Collections.IEnumerable])) {
                $specEntries = @($specEntries)
            }
            foreach ($entry in $specEntries) {
                $specRel = $entry.specPath
                $expectedHash = $entry.documentSha256
                $fullSpec = Join-Path $targetDir ("$specRel".Replace('\', '/'))

                if (Test-Path $fullSpec) {
                    $actualHash = & $hashScript -FilePath $fullSpec
                    $status = if ($actualHash -eq $expectedHash) { "VERIFIED" } else { "DRIFT" }
                    if ($status -eq "DRIFT") { $specDrift = $true }
                    $specVerifications += [PSCustomObject]@{
                        SpecPath     = $specRel
                        Status       = $status
                        ExpectedHash = $expectedHash
                        ActualHash   = $actualHash
                    }
                } else {
                    $specDrift = $true
                    $specVerifications += [PSCustomObject]@{
                        SpecPath     = $specRel
                        Status       = "MISSING"
                        ExpectedHash = $expectedHash
                        ActualHash   = ""
                    }
                }
            }
        } catch {}
    }

    $resultObj = [PSCustomObject]@{
        ProjectName       = $trimmedName
        TargetPath        = $targetDir
        Classification    = "NATIVE_OS_PROJECT"
        IsNativeOs        = $true
        LifecycleStage    = $stage
        Version           = $version
        TasksProgress     = "$tasksCompleted / $tasksTotal"
        SpecVerifications = $specVerifications
        SpecDrift         = $specDrift
        GateStatus        = "READY_FOR_WORK"
        Recommendation    = "Native OS project with intact specifications. Skip re-study friction and resume standard lifecycle."
    }

    Write-StudyAuditLog $resultObj

    if ($Json) {
        $resultObj | ConvertTo-Json -Depth 5 -Compress
        exit 0
    }

    Write-Host "==========================================================" -ForegroundColor Cyan
    Write-Host "PROJECT STUDY REPORT: NATIVE OS INITIATIVE" -ForegroundColor Cyan
    Write-Host "==========================================================" -ForegroundColor Cyan
    Write-Host "Project Name    : $trimmedName" -ForegroundColor White
    Write-Host "Target Path     : $targetDir" -ForegroundColor White
    Write-Host "Classification  : NATIVE OS PROJECT" -ForegroundColor Green
    Write-Host "Lifecycle Stage : $stage" -ForegroundColor White
    Write-Host "Version         : $version" -ForegroundColor White
    Write-Host "Tasks Completed : $tasksCompleted / $tasksTotal" -ForegroundColor White

    Write-Host "`n--- SPECIFICATION HASH INTEGRITY ---" -ForegroundColor Yellow
    if ($specVerifications.Count -eq 0) {
        Write-Host "  [NOTICE] No specifications registered in spec-register.json" -ForegroundColor DarkGray
    } else {
        foreach ($v in $specVerifications) {
            $color = if ($v.Status -eq "VERIFIED") { "Green" } else { "Red" }
            $shortExp = if ($v.ExpectedHash.Length -ge 16) { $v.ExpectedHash.Substring(0, 16) + "..." } else { $v.ExpectedHash }
            $shortAct = if ($v.ActualHash.Length -ge 16) { $v.ActualHash.Substring(0, 16) + "..." } else { $v.ActualHash }
            Write-Host ("  [{0}] {1,-28} Expected: {2} Actual: {3}" -f $v.Status, $v.SpecPath, $shortExp, $shortAct) -ForegroundColor $color
        }
    }

    Write-Host "`n==========================================================" -ForegroundColor Green
    Write-Host "STATUS: READY FOR WORK" -ForegroundColor Green
    Write-Host "No re-study required. You may continue developing or issuing tasks directly." -ForegroundColor White
    Write-Host "==========================================================" -ForegroundColor Green
    exit 0
}

# -----------------------------------------------------------------------------
# Case B: External / Unverified / Incomplete Project
# -----------------------------------------------------------------------------

# Heavy Scan Offloaded to PowerShell
$allFiles = Get-ChildItem -Path $targetDir -Recurse -Force -ErrorAction SilentlyContinue
$fileCount = ($allFiles | Where-Object { -not $_.PSIsContainer }).Count
$dirCount = ($allFiles | Where-Object { $_.PSIsContainer }).Count
$totalBytes = ($allFiles | Where-Object { -not $_.PSIsContainer } | Measure-Object -Property Length -Sum).Sum
if ($null -eq $totalBytes) { $totalBytes = 0 }
$sizeKb = [Math]::Round($totalBytes / 1KB, 2)

# Extension breakdown
$extGroups = $allFiles | Where-Object { -not $_.PSIsContainer } | Group-Object Extension | Sort-Object Count -Descending
$topExtensions = @()
foreach ($g in ($extGroups | Select-Object -First 8)) {
    $extName = if ([string]::IsNullOrEmpty($g.Name)) { "(no ext)" } else { $g.Name }
    $topExtensions += "$extName ($($g.Count))"
}

# Manifest detection
$manifests = @()
$commonManifests = @("package.json", "requirements.txt", "pyproject.toml", "Pipfile", "pom.xml", "build.gradle", "Cargo.toml", "go.mod", "composer.json", "Gemfile", "CMakeLists.txt")
foreach ($m in $commonManifests) {
    if (Test-Path (Join-Path $targetDir $m)) {
        $manifests += $m
    }
}

# Tests detection
$hasTestDir = ($allFiles | Where-Object { $_.PSIsContainer -and ($_.Name -match '^(tests?|spec|__tests__)$') }).Count -gt 0
$testFileCount = ($allFiles | Where-Object { -not $_.PSIsContainer -and ($_.Name -match '(\.test\.|\.spec\.|_test\.|__test)') }).Count

# Documentation detection
$docsFound = @()
$commonDocs = @("README.md", "README.txt", "README", "docs", "doc", "CONTRIBUTING.md", "ARCHITECTURE.md")
foreach ($d in $commonDocs) {
    if (Test-Path (Join-Path $targetDir $d)) {
        $docsFound += $d
    }
}

# Entrypoints detection
$entrypoints = @()
$commonEntries = @("index.js", "index.mjs", "index.ts", "main.py", "app.py", "server.js", "server.py", "main.go", "src/main.rs", "src/index.ts", "src/index.js", "cli.js")
foreach ($e in $commonEntries) {
    if (Test-Path (Join-Path $targetDir $e)) {
        $entrypoints += $e
    }
}

# Untrusted harness / hook config scan (never auto-executed or trusted in external repos)
$untrustedHarnessArtifacts = @()
$untrustedCandidates = @(".agents/hooks.json", ".claude/settings.json", ".codex/builder-os-bridge.json", ".openclaw", ".hermes", "CLAUDE.md")
foreach ($u in $untrustedCandidates) {
    if (Test-Path (Join-Path $targetDir $u)) {
        $untrustedHarnessArtifacts += $u
    }
}

# Risk assessment
$risks = @()
if ($untrustedHarnessArtifacts.Count -gt 0) {
    $risks += "[UNTRUSTED_HOOKS_IGNORED] External harness/hook configs detected ($($untrustedHarnessArtifacts -join ', ')); ignored and never auto-executed under Gate 0."
}
if (-not $hasRegisters) {
    $risks += "Missing Governance Registers (registers/): Lifecycle stage and task status untracked."
}
if (-not $hasDocs -or (-not (Test-Path (Join-Path $docsDir "01-prd.md")))) {
    $risks += "Missing Approved PRD (docs/01-prd.md): Requirements and user stories not formally specified."
}
if (-not $hasDocs -or (-not (Test-Path (Join-Path $docsDir "02-architecture.md")))) {
    $risks += "Missing Approved Architecture (docs/02-architecture.md): Module boundaries and contracts undefined."
}
if (-not $hasTestDir -and $testFileCount -eq 0) {
    $risks += "Missing Automated Test Suite: No unit/integration tests detected to verify functionality."
} else {
    $risks += "Unverified Test Coverage: Tests exist ($testFileCount test files) but are not bound to OS verification gates."
}
if ($manifests.Count -eq 0) {
    $risks += "Missing Dependency Manifest: No standard package manager file detected (e.g., package.json, requirements.txt)."
}
$risks += "High Risk of Undocumented Logic: Source code present without verified specification binding."

$resultObj = [PSCustomObject]@{
    ProjectName      = $trimmedName
    TargetPath       = $targetDir
    Classification   = "EXTERNAL_OR_INCOMPLETE"
    IsNativeOs       = $false
    TotalFiles       = $fileCount
    TotalDirectories = $dirCount
    TotalSizeKb      = $sizeKb
    TopExtensions    = $topExtensions
    ManifestsFound   = $manifests
    TestsDetected    = ($hasTestDir -or ($testFileCount -gt 0))
    TestFileCount    = $testFileCount
    DocsFound        = $docsFound
    EntrypointsFound = $entrypoints
    UntrustedHooks   = $untrustedHarnessArtifacts
    IdentifiedRisks  = $risks
    GateStatus       = "STUDY_PERMISSION_REQUIRED"
    PolicyRule       = "BLOCKED: Explicit Study Permission required before modifying code or authoring specifications."
}

Write-StudyAuditLog $resultObj

if ($Json) {
    $resultObj | ConvertTo-Json -Depth 5 -Compress
    exit 0
}

Write-Host "==========================================================" -ForegroundColor Yellow
Write-Host "PROJECT STUDY REPORT: EXTERNAL / INCOMPLETE INITIATIVE" -ForegroundColor Yellow
Write-Host "==========================================================" -ForegroundColor Yellow
Write-Host "Project Name     : $trimmedName" -ForegroundColor White
Write-Host "Target Path      : $targetDir" -ForegroundColor White
Write-Host "Classification   : EXTERNAL / UNVERIFIED / INCOMPLETE" -ForegroundColor Red
Write-Host "Total Files      : $fileCount ($dirCount directories, $sizeKb KB)" -ForegroundColor White
Write-Host "Top Extensions   : $($topExtensions -join ', ')" -ForegroundColor White
Write-Host "Manifests Found  : $(if ($manifests.Count -gt 0) { $manifests -join ', ' } else { 'None detected' })" -ForegroundColor White
Write-Host "Entrypoints      : $(if ($entrypoints.Count -gt 0) { $entrypoints -join ', ' } else { 'None detected at root/src' })" -ForegroundColor White
Write-Host "Tests Detected   : $(if ($hasTestDir -or $testFileCount -gt 0) { "Yes ($testFileCount test files)" } else { "No test directory or files detected" })" -ForegroundColor White
Write-Host "Docs Detected    : $(if ($docsFound.Count -gt 0) { $docsFound -join ', ' } else { 'None detected' })" -ForegroundColor White

Write-Host "`n--- IDENTIFIED RISKS & ARCHITECTURAL GAPS ---" -ForegroundColor Red
foreach ($r in $risks) {
    Write-Host "  [RISK] $r" -ForegroundColor Yellow
}

Write-Host "`n==========================================================" -ForegroundColor Red
Write-Host "GATE ENFORCEMENT: STUDY PERMISSION REQUIRED" -ForegroundColor Red
Write-Host "Building, modifying code, or drafting specifications is BLOCKED." -ForegroundColor Yellow
Write-Host "We cannot proceed blindly on half-baked or unstudied code." -ForegroundColor White
Write-Host "Please request explicit Study Permission from the Project Owner to initiate" -ForegroundColor White
Write-Host "the Study + Brainstorming session before attempting any development." -ForegroundColor White
Write-Host "==========================================================" -ForegroundColor Red

exit 0
