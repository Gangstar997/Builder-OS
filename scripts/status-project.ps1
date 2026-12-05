# scripts/status-project.ps1
# Comprehensive project state reconstruction & inspection utility.
# Reconstructs true state 100% from on-disk registers, specs, and audit trails.
# Provides crash recovery guidance, spec verification, and active task tracking.
param(
    [Parameter(Position=0)][string]$Name,
    [switch]$All,
    [switch]$Json
)

$wsRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot "harness-lib.ps1")
$projectsDir = [System.IO.Path]::GetFullPath((Join-Path $wsRoot "projects"))
$verifyHashScript = Join-Path $PSScriptRoot "verify-hash.ps1"
$contextFile = Join-Path $wsRoot ".agents/active-context.json"
$harnessPlan = Get-HarnessPlan -WsRoot $wsRoot
$activeHarnessId = if ($harnessPlan -and $harnessPlan.activeHarness) { "$($harnessPlan.activeHarness)" } else { "antigravity" }
$activeHarnessMode = if ($harnessPlan -and $harnessPlan.harnesses -and ($harnessPlan.harnesses.PSObject.Properties.Name -contains $activeHarnessId)) {
    "$($harnessPlan.harnesses.$activeHarnessId.hookMode)"
} else {
    "native-pre-post"
}

# Helper to read active project
function Get-ActiveProjectName {
    if (Test-Path $contextFile) {
        try {
            $ctx = Get-Content -Path $contextFile -Raw | ConvertFrom-Json
            if ($ctx.activeProject) { return $ctx.activeProject.Trim() }
        } catch {}
    }
    return $null
}

# Helper to inspect project GitHub origin remote
function Get-GitHubRemoteStatus([string]$ProjDir) {
    if ((Get-Command git -ErrorAction SilentlyContinue) -and (Test-Path (Join-Path $ProjDir ".git"))) {
        $url = (& git -C $ProjDir remote get-url origin 2>$null)
        if ($LASTEXITCODE -eq 0 -and -not [string]::IsNullOrWhiteSpace("$url")) {
            return "CONNECTED: $("$url".Trim())"
        }
    }
    return "NOT_CONNECTED"
}

# -------------------------------------------------------------
# MODE A: Enumerate All Projects (-All)
# -------------------------------------------------------------
if ($All) {
    if (-not (Test-Path $projectsDir)) {
        Write-Error "No projects directory found at $projectsDir."
        exit 1
    }

    $allDirs = Get-ChildItem -Path $projectsDir -Directory
    $activeProj = Get-ActiveProjectName
    $summaryList = [System.Collections.Generic.List[PSCustomObject]]::new()

    foreach ($dir in $allDirs) {
        $pName = $dir.Name
        $isActive = ($pName -eq $activeProj)
        $projRegPath = Join-Path $dir.FullName "registers/project-register.json"
        $specRegPath = Join-Path $dir.FullName "registers/spec-register.json"
        $taskRegPath = Join-Path $dir.FullName "registers/task-register.json"

        $stage = "UNKNOWN"
        $version = "1.0.0"
        $tasksCompleted = 0
        $tasksTotal = 0
        $hasDrift = $false

        if (Test-Path $projRegPath) {
            try {
                $pReg = Get-Content -Path $projRegPath -Raw | ConvertFrom-Json
                if ($pReg.stage) { $stage = $pReg.stage }
                if ($pReg.version) { $version = $pReg.version }
            } catch {}
        }

        if (Test-Path $taskRegPath) {
            try {
                $tReg = Get-Content -Path $taskRegPath -Raw | ConvertFrom-Json
                if (-not ($tReg -is [System.Collections.IEnumerable])) { $tReg = @($tReg) }
                $tasksTotal = @($tReg).Count
                $tasksCompleted = @($tReg | Where-Object { $_.status -eq "COMPLETED" }).Count
            } catch {}
        }

        if (Test-Path $specRegPath) {
            try {
                $sReg = Get-Content -Path $specRegPath -Raw | ConvertFrom-Json
                if (-not ($sReg -is [System.Collections.IEnumerable])) { $sReg = @($sReg) }
                foreach ($entry in $sReg) {
                    if ($entry.specPath -and $entry.documentSha256) {
                        $fullPath = Join-Path $dir.FullName ("$($entry.specPath)".Replace('\', '/'))
                        if (Test-Path $fullPath) {
                            $actualHash = & $verifyHashScript -FilePath $fullPath
                            if ($actualHash -ne $entry.documentSha256) { $hasDrift = $true }
                        } else {
                            $hasDrift = $true
                        }
                    }
                }
            } catch {}
        }

        $remoteStatus = Get-GitHubRemoteStatus $dir.FullName

        $summaryList.Add([PSCustomObject]@{
            Active         = if ($isActive) { "[ACTIVE]" } else { " " }
            ProjectName    = $pName
            Stage          = $stage
            Version        = $version
            Tasks          = "$tasksCompleted / $tasksTotal"
            SpecIntegrity  = if ($hasDrift) { "DRIFT_DETECTED" } else { "VERIFIED" }
            GitHubRemote   = $remoteStatus
            Location       = $dir.FullName
        })
    }

    if ($Json) {
        Write-Output ($summaryList | ConvertTo-Json -Depth 5)
    } else {
        Write-Host "==========================================================" -ForegroundColor Cyan
        Write-Host "ORGANIZATION OS: ALL PROJECTS SUMMARY" -ForegroundColor Cyan
        Write-Host "==========================================================" -ForegroundColor Cyan
        $summaryList | Format-Table -Property Active, ProjectName, Stage, Version, Tasks, SpecIntegrity, GitHubRemote -AutoSize
    }
    exit 0
}

# -------------------------------------------------------------
# MODE B: Single Project Detailed State Reconstruction
# -------------------------------------------------------------
$targetName = $null

if (-not [string]::IsNullOrWhiteSpace($Name)) {
    $targetName = $Name.Trim()
} else {
    $activeProj = Get-ActiveProjectName
    if ($activeProj -and (Test-Path (Join-Path $projectsDir $activeProj))) {
        $targetName = $activeProj
    } else {
        $existingProjects = Get-ChildItem -Path $projectsDir -Directory
        if ($existingProjects.Count -eq 1) {
            $targetName = $existingProjects[0].Name
        } elseif ($existingProjects.Count -gt 1) {
            Write-Host "Multiple projects exist ($($existingProjects.Name -join ', '))." -ForegroundColor Yellow
            Write-Host "Please specify a project: status-project.ps1 -Name <project-name>, or use -All to view all." -ForegroundColor White
            exit 1
        } else {
            Write-Error "No projects found under $projectsDir."
            exit 1
        }
    }
}

# Validate project name & path containment
if ($targetName -notmatch '^[a-zA-Z0-9_\-]+$') {
    Write-Error "Security Violation: Project name '$targetName' contains invalid characters."
    exit 1
}

$projectDir = [System.IO.Path]::GetFullPath((Join-Path $projectsDir $targetName))
$prefix = $projectsDir
if (-not $prefix.EndsWith([System.IO.Path]::DirectorySeparatorChar.ToString())) {
    $prefix += [System.IO.Path]::DirectorySeparatorChar
}

if (-not $projectDir.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase) -or $projectDir -eq $projectsDir) {
    Write-Error "Security Violation: Project path '$projectDir' escapes designated projects directory."
    exit 1
}

if (-not (Test-Path $projectDir)) {
    Write-Error "Project directory not found: $projectDir"
    exit 1
}

# Read Registers
$projRegPath     = Join-Path $projectDir "registers/project-register.json"
$specRegPath     = Join-Path $projectDir "registers/spec-register.json"
$taskRegPath     = Join-Path $projectDir "registers/task-register.json"
$approvalRegPath = Join-Path $projectDir "registers/approval-register.json"
$decisionRegPath = Join-Path $projectDir "registers/decision-register.json"

$projReg = if (Test-Path $projRegPath) { try { Get-Content $projRegPath -Raw | ConvertFrom-Json } catch { $null } } else { $null }
$specReg = if (Test-Path $specRegPath) { try { Get-Content $specRegPath -Raw | ConvertFrom-Json } catch { @() } } else { @() }
$taskReg = if (Test-Path $taskRegPath) { try { Get-Content $taskRegPath -Raw | ConvertFrom-Json } catch { @() } } else { @() }
$appReg  = if (Test-Path $approvalRegPath) { try { Get-Content $approvalRegPath -Raw | ConvertFrom-Json } catch { @() } } else { @() }
$decReg  = if (Test-Path $decisionRegPath) { try { Get-Content $decisionRegPath -Raw | ConvertFrom-Json } catch { @() } } else { @() }

if ($specReg -and -not ($specReg -is [System.Collections.IEnumerable])) { $specReg = @($specReg) }
if ($taskReg -and -not ($taskReg -is [System.Collections.IEnumerable])) { $taskReg = @($taskReg) }
if ($appReg  -and -not ($appReg  -is [System.Collections.IEnumerable])) { $appReg  = @($appReg) }
if ($decReg  -and -not ($decReg  -is [System.Collections.IEnumerable])) { $decReg  = @($decReg) }

# 1. Spec Verification & Drift Check
$specReport = [System.Collections.Generic.List[PSCustomObject]]::new()
$anySpecDrift = $false
$prdLocked = $false
$archLocked = $false

foreach ($entry in $specReg) {
    if ($entry.specPath) {
        $fullPath = Join-Path $projectDir ("$($entry.specPath)".Replace('\', '/'))
        $statusStr = "UNKNOWN"
        $actualSha = "N/A"

        if (Test-Path $fullPath) {
            $actualSha = & $verifyHashScript -FilePath $fullPath
            if ($entry.status -eq "LOCKED") {
                if ($actualSha -eq $entry.documentSha256) {
                    $statusStr = "VERIFIED_LOCKED"
                    if ($entry.specPath -match "01-prd") { $prdLocked = $true }
                    if ($entry.specPath -match "02-architecture") { $archLocked = $true }
                } else {
                    $statusStr = "DRIFT_DETECTED"
                    $anySpecDrift = $true
                }
            } else {
                $statusStr = "UNLOCKED_DRAFT"
            }
        } else {
            $statusStr = "FILE_MISSING"
            $anySpecDrift = $true
        }

        $specReport.Add([PSCustomObject]@{
            SpecFile     = $entry.specPath
            Status       = $statusStr
            ExpectedHash = if ($entry.documentSha256) { $entry.documentSha256.Substring(0, 16) + "..." } else { "N/A" }
            ActualHash   = if ($actualSha -ne "N/A") { $actualSha.Substring(0, 16) + "..." } else { "N/A" }
        })
    }
}

# Check un-registered spec drafts
$prdFile = Join-Path $projectDir "docs/01-prd.md"
$archFile = Join-Path $projectDir "docs/02-architecture.md"
if ((Test-Path $prdFile) -and (-not ($specReg | Where-Object { $_.specPath -match "01-prd" }))) {
    $specReport.Add([PSCustomObject]@{
        SpecFile     = "docs/01-prd.md"
        Status       = "DRAFT_UNLOCKED"
        ExpectedHash = "NOT_LOCKED"
        ActualHash   = (& $verifyHashScript -FilePath $prdFile).Substring(0, 16) + "..."
    })
}
if ((Test-Path $archFile) -and (-not ($specReg | Where-Object { $_.specPath -match "02-architecture" }))) {
    $specReport.Add([PSCustomObject]@{
        SpecFile     = "docs/02-architecture.md"
        Status       = "DRAFT_UNLOCKED"
        ExpectedHash = "NOT_LOCKED"
        ActualHash   = (& $verifyHashScript -FilePath $archFile).Substring(0, 16) + "..."
    })
}

# 2. Task & Token Analysis
$totalTasks = @($taskReg).Count
$completedTasks = @($taskReg | Where-Object { $_.status -eq "COMPLETED" }).Count
$inProgressTask = $taskReg | Where-Object { $_.status -eq "IN_PROGRESS" } | Select-Object -First 1

$nowUtc = (Get-Date).ToUniversalTime()
$activeTokens = @()
foreach ($tok in $appReg) {
    if ($tok.status -eq "ACTIVE") {
        try {
            $exp = [DateTime]::Parse($tok.expiresAtUtc).ToUniversalTime()
            if ($nowUtc -le $exp) { $activeTokens += $tok }
        } catch {}
    }
}

# 3. Crash Recovery & Next Recommended Action
$currentStage = if ($projReg -and $projReg.stage) { $projReg.stage } else { "IDEA" }
$remoteStatus = Get-GitHubRemoteStatus $projectDir
$nextStep = ""

if ($anySpecDrift) {
    $nextStep = "CRITICAL: Specification drift detected! Restore approved file or request formal Specification Delta from Project Owner."
} elseif ($remoteStatus -eq "NOT_CONNECTED" -and (-not $prdLocked)) {
    $nextStep = "GitHub Remote Gate (NOT_CONNECTED): Connect an empty GitHub repository (origin) before Gate 1 PRD locking for immutable history & crash protection, then complete Stage 1 (PRD Drafting)."
} elseif ($currentStage -eq "IDEA" -or (-not (Test-Path $prdFile))) {
    $nextStep = "Stage 1 (PRD Drafting): Elicit requirements using sdd-clarify/sdd-prd and request Gate 1 Sign-Off."
} elseif (-not $prdLocked) {
    $nextStep = "Stage 2 (PRD Approval): Complete independent adversarial review and obtain Project Owner Gate 1 PRD Sign-Off."
} elseif ($currentStage -eq "ARCHITECT" -and (-not $archLocked)) {
    $nextStep = "Stage 3 (Architecture Approval): Author ADRs, complete independent security review, and obtain Gate 2 Architecture Sign-Off."
} elseif ($totalTasks -eq 0) {
    $nextStep = "Stage 4 (Task Breakdown): Populate registers/task-register.json (TASK-001 through TASK-NNN) based on approved architecture."
} elseif ($activeTokens.Count -eq 0 -and $completedTasks -lt $totalTasks) {
    $nextTask = if ($inProgressTask) { $inProgressTask } else { ($taskReg | Where-Object { $_.status -ne "COMPLETED" } | Select-Object -First 1) }
    $nextTaskId = if ($nextTask.taskId) { $nextTask.taskId } else { $nextTask.id }
    $nextStep = "Stage 5 (Task Authorization): Request Task Approval Token ($nextTaskId) from Project Owner to begin TDD implementation."
} elseif ($activeTokens.Count -gt 0) {
    $tok = $activeTokens[0]
    $nextStep = "Stage 6 (TDD Implementation): Execute unit tests and implementation for $($tok.taskId) within declared file scope ($($tok.allowedFiles -join ', '))."
} elseif ($completedTasks -eq $totalTasks -and $totalTasks -gt 0) {
    $nextStep = "Stage 7 (Release): All tasks completed with passing test suites. Ready for Production Release Sign-Off (Gate 5)."
} else {
    $nextStep = "Inspect registers and resume active workflow."
}

# Construct Report Object
$fullReport = [PSCustomObject]@{
    ProjectName          = $targetName
    Location             = $projectDir
    Stage                = $currentStage
    Version              = if ($projReg.version) { $projReg.version } else { "1.0.0" }
    Owner                = if ($projReg.owner) { $projReg.owner } else { "ProjectOwner" }
    GitHubRemote         = $remoteStatus
    ActiveHarness        = $activeHarnessId
    HarnessHookMode      = $activeHarnessMode
    SpecDrift            = $anySpecDrift
    Specifications       = $specReport
    DecisionsCount       = $decReg.Count
    TasksTotal           = $totalTasks
    TasksCompleted       = $completedTasks
    ActiveApprovalTokens = $activeTokens.Count
    NextRecommendedStep  = $nextStep
}

if ($Json) {
    Write-Output ($fullReport | ConvertTo-Json -Depth 6)
} else {
    Write-Host "==========================================================" -ForegroundColor Cyan
    Write-Host "PROJECT STATE RECONSTRUCTION REPORT: $targetName" -ForegroundColor Cyan
    Write-Host "==========================================================" -ForegroundColor Cyan
    Write-Host "Project Name        : $($fullReport.ProjectName)" -ForegroundColor White
    Write-Host "Location            : $($fullReport.Location)" -ForegroundColor White
    Write-Host "Lifecycle Stage     : $($fullReport.Stage)" -ForegroundColor Yellow
    Write-Host "Version             : $($fullReport.Version)" -ForegroundColor White
    Write-Host "Owner               : $($fullReport.Owner)" -ForegroundColor White
    Write-Host "GitHub Remote       : $($fullReport.GitHubRemote)" -ForegroundColor $(if ($fullReport.GitHubRemote -eq "NOT_CONNECTED") { "Yellow" } else { "Green" })
    Write-Host "Active Harness      : $($fullReport.ActiveHarness) ($($fullReport.HarnessHookMode))" -ForegroundColor Cyan
    Write-Host "ADRs Registered     : $($fullReport.DecisionsCount)" -ForegroundColor White
    Write-Host "Tasks Progress      : $($fullReport.TasksCompleted) / $($fullReport.TasksTotal) completed" -ForegroundColor White
    Write-Host "Active Token Scopes : $($fullReport.ActiveApprovalTokens) active" -ForegroundColor White

    if ($fullReport.GitHubRemote -eq "NOT_CONNECTED" -and (-not $prdLocked)) {
        Write-Host "`n--- GITHUB REMOTE CONNECTION GATE ---" -ForegroundColor Yellow
        Write-Host "  Connect an empty GitHub repo (git remote add origin <url>) before Gate 1 for:" -ForegroundColor Gray
        Write-Host "    1. Immutable Version History (locked PRD/Architecture hashes, DELTA changes, TDD milestones)" -ForegroundColor Gray
        Write-Host "    2. Disaster & Crash Protection (zero loss of code, registers, or audit trails)" -ForegroundColor Gray
    }

    Write-Host "`n--- SPECIFICATION HASH INTEGRITY ---" -ForegroundColor Yellow
    if ($specReport.Count -gt 0) {
        $specReport | Format-Table -Property SpecFile, Status, ExpectedHash, ActualHash -AutoSize
    } else {
        Write-Host "  No specification files registered yet." -ForegroundColor Gray
    }

    Write-Host "--- RECOVERY & NEXT RECOMMENDED STEP ---" -ForegroundColor Green
    Write-Host "  $($fullReport.NextRecommendedStep)" -ForegroundColor Green
    Write-Host "==========================================================" -ForegroundColor Cyan
}
exit 0
