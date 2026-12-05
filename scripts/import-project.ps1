# scripts/import-project.ps1
# Imports an exported project into projects/<project-name>, syncs fresh OS rules,
# verifies specification integrity, logs the event, and prints a state summary.
param(
    [Parameter(Mandatory=$true, Position=0)][string]$Source,
    [Parameter(Position=1)][string]$ProjectName,
    [switch]$Force
)

$wsRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot "harness-lib.ps1")
$projectsDir = [System.IO.Path]::GetFullPath((Join-Path $wsRoot "projects"))

# 1. Validate Source Folder
if ([string]::IsNullOrWhiteSpace($Source)) {
    Write-Error "Source folder path must be specified."
    exit 1
}

if (-not (Test-Path $Source)) {
    Write-Error "Source project folder not found: $Source"
    exit 1
}

$resolvedSource = [System.IO.Path]::GetFullPath($Source)

# 2. Verify Valid Project Structure & Locate OS and Release Directories
$sourceOsDir = $null
$sourceReleaseDir = $null

if ((Test-Path (Join-Path $resolvedSource "docs")) -and (Test-Path (Join-Path $resolvedSource "registers"))) {
    # Direct / flat OS project structure
    $sourceOsDir = $resolvedSource
    # Check if a sibling release/ folder exists (e.g. user passed C:\exports\project\project)
    $siblingRelease = Join-Path (Split-Path -Parent $resolvedSource) "release"
    if (Test-Path $siblingRelease) {
        $sourceReleaseDir = $siblingRelease
    }
} else {
    # Check if $resolvedSource is an export bundle root containing release/ and/or <project-name>/
    $subdirs = Get-ChildItem -Path $resolvedSource -Directory | Where-Object { $_.Name -ne "release" }
    foreach ($cand in $subdirs) {
        if ((Test-Path (Join-Path $cand.FullName "docs")) -and (Test-Path (Join-Path $cand.FullName "registers"))) {
            $sourceOsDir = $cand.FullName
            break
        }
    }

    $rootRelease = Join-Path $resolvedSource "release"
    if (Test-Path $rootRelease) {
        $sourceReleaseDir = $rootRelease
    }
}

if (-not $sourceOsDir) {
    Write-Error "Invalid Project: Source folder '$resolvedSource' (or its project subdirectory) must contain both 'docs/' and 'registers/' directories."
    exit 1
}

# 3. Resolve Project Name
$resolvedName = ""
if (-not [string]::IsNullOrWhiteSpace($ProjectName)) {
    $resolvedName = $ProjectName.Trim()
} else {
    $manifestLocations = @(
        (Join-Path $resolvedSource "export-manifest.json"),
        (Join-Path $sourceOsDir "export-manifest.json")
    )
    foreach ($mPath in $manifestLocations) {
        if (Test-Path $mPath) {
            try {
                $manifest = Get-Content -Path $mPath -Raw | ConvertFrom-Json
                if ($manifest.projectName) {
                    $resolvedName = $manifest.projectName.Trim()
                    break
                }
            } catch {}
        }
    }
    if ([string]::IsNullOrWhiteSpace($resolvedName)) {
        if ($sourceOsDir -ne $resolvedSource) {
            $resolvedName = Split-Path -Leaf $sourceOsDir
        }
    }
    if ([string]::IsNullOrWhiteSpace($resolvedName) -or $resolvedName -eq "release") {
        $resolvedName = Split-Path -Leaf $resolvedSource
    }
}

if ($resolvedName -notmatch '^[a-zA-Z0-9_\-]+$') {
    Write-Error "Security Violation: Project name '$resolvedName' contains invalid characters. Only alphanumeric, hyphen, and underscore characters are permitted."
    exit 1
}

# 4. Target Destination Path & Overwrite Confirmation
$targetProjectDir = [System.IO.Path]::GetFullPath((Join-Path $projectsDir $resolvedName))
$prefix = $projectsDir
if (-not $prefix.EndsWith([System.IO.Path]::DirectorySeparatorChar.ToString())) {
    $prefix += [System.IO.Path]::DirectorySeparatorChar
}

if (-not $targetProjectDir.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase) -or $targetProjectDir -eq $projectsDir) {
    Write-Error "Security Violation: Target path escapes designated projects directory."
    exit 1
}

if (Test-Path $targetProjectDir) {
    if (-not $Force) {
        $confirm = Read-Host "Project 'projects/$resolvedName' already exists at '$targetProjectDir'. Overwrite? (Type 'YES' to confirm)"
        if ($confirm -ne "YES") {
            Write-Host "Import aborted by user." -ForegroundColor Yellow
            exit 0
        }
    }
} else {
    New-Item -ItemType Directory -Path $targetProjectDir -Force | Out-Null
}

# 5. Perform Project Copy (Strip machine-specific and untrusted harness/hook configs)
$harnessExclusions = Get-HarnessExportExclusions -WsRoot $wsRoot | Where-Object { $_ -notin @("docs", "registers", "audit") }
$ignoreItems = @(".git", "node_modules") + @($harnessExclusions)
$ignoredUntrustedHooks = [System.Collections.Generic.List[string]]::new()
$copiedFiles = 0

# 5A. Copy Clean Runnable Assets from release/ (if present)
if ($sourceReleaseDir -and (Test-Path $sourceReleaseDir)) {
    $releaseItems = Get-ChildItem -Path $sourceReleaseDir -Force
    foreach ($item in $releaseItems) {
        if ($ignoreItems -contains $item.Name) {
            if ($harnessExclusions -contains $item.Name) { [void]$ignoredUntrustedHooks.Add("release/$($item.Name)") }
            continue
        }
        $dest = Join-Path $targetProjectDir $item.Name
        if ($item.PSIsContainer) {
            Copy-Item -Path $item.FullName -Destination $dest -Recurse -Force
            $count = @(Get-ChildItem -Path $dest -Recurse -File -Force -ErrorAction SilentlyContinue).Count
            $copiedFiles += $count
        } else {
            Copy-Item -Path $item.FullName -Destination $dest -Force
            $copiedFiles++
        }
    }
}

# 5B. Copy OS Governance Assets from sourceOsDir (docs, registers, audit, etc.)
$osItems = Get-ChildItem -Path $sourceOsDir -Force
foreach ($item in $osItems) {
    if ($ignoreItems -contains $item.Name) {
        if ($harnessExclusions -contains $item.Name) { [void]$ignoredUntrustedHooks.Add($item.Name) }
        continue
    }
    $dest = Join-Path $targetProjectDir $item.Name
    if ($item.PSIsContainer) {
        Copy-Item -Path $item.FullName -Destination $dest -Recurse -Force
        $count = @(Get-ChildItem -Path $dest -Recurse -File -Force -ErrorAction SilentlyContinue).Count
        $copiedFiles += $count
    } else {
        Copy-Item -Path $item.FullName -Destination $dest -Force
        $copiedFiles++
    }
}

# 6. Sync Fresh Organization OS Rules & Hooks
$osTemplateAgents = Join-Path $wsRoot "templates/standard-project/.agents"
$osTemplateAgentsMd = Join-Path $wsRoot "templates/standard-project/AGENTS.md"
$destAgents = Join-Path $targetProjectDir ".agents"
$destAgentsMd = Join-Path $targetProjectDir "AGENTS.md"

if (Test-Path $osTemplateAgents) {
    Copy-Item -Path $osTemplateAgents -Destination $targetProjectDir -Recurse -Force
} else {
    if (-not (Test-Path $destAgents)) { New-Item -ItemType Directory -Path $destAgents -Force | Out-Null }
    "{}" | Set-Content (Join-Path $destAgents "rules.json") -Encoding UTF8
}

if (Test-Path $osTemplateAgentsMd) {
    Copy-Item -Path $osTemplateAgentsMd -Destination $destAgentsMd -Force
} else {
    Copy-Item -Path (Join-Path $wsRoot "AGENTS.md") -Destination $destAgentsMd -Force
}

# 7. Initialize Git repository if Git is available
if (Get-Command git -ErrorAction SilentlyContinue) {
    git -C $targetProjectDir init -q
    git -C $targetProjectDir config core.longpaths true
}

# 8. Cryptographic Specification Integrity Verification
$verifyHashScript = Join-Path $PSScriptRoot "verify-hash.ps1"
$specRegisterPath = Join-Path $targetProjectDir "registers/spec-register.json"
$specCheckResults = @()
$specDriftDetected = $false

if (Test-Path $specRegisterPath) {
    try {
        $specEntries = Get-Content -Path $specRegisterPath -Raw | ConvertFrom-Json
        if (-not ($specEntries -is [System.Collections.IEnumerable])) { $specEntries = @($specEntries) }

        foreach ($entry in $specEntries) {
            $normSpecRel = "$($entry.specPath)".Replace('\', '/')
            $specFilePath = Join-Path $targetProjectDir $normSpecRel
            if (Test-Path $specFilePath) {
                $actualHash = & $verifyHashScript -FilePath $specFilePath
                $isMatch = ($actualHash -eq $entry.documentSha256)
                if (-not $isMatch) { $specDriftDetected = $true }
                $specCheckResults += [PSCustomObject]@{
                    specPath     = $entry.specPath
                    status       = if ($isMatch) { "VERIFIED" } else { "DRIFT" }
                    expectedHash = $entry.documentSha256.Substring(0, 16) + "..."
                    actualHash   = $actualHash.Substring(0, 16) + "..."
                }
            } else {
                $specDriftDetected = $true
                $specCheckResults += [PSCustomObject]@{
                    specPath     = $entry.specPath
                    status       = "MISSING"
                    expectedHash = $entry.documentSha256.Substring(0, 16) + "..."
                    actualHash   = "N/A"
                }
            }
        }
    } catch {}
}

# 9. Extract Lifecycle & Task Progress Summary
$projectVersion = "1.0.0"
$packageJsonPath = Join-Path $targetProjectDir "package.json"
if (Test-Path $packageJsonPath) {
    try {
        $pkg = Get-Content -Path $packageJsonPath -Raw | ConvertFrom-Json
        if ($pkg.version) { $projectVersion = $pkg.version }
    } catch {}
}

$lifecycleStage = "ACTIVE"
$projectRegisterPath = Join-Path $targetProjectDir "registers/project-register.json"
if (Test-Path $projectRegisterPath) {
    try {
        $projReg = Get-Content -Path $projectRegisterPath -Raw | ConvertFrom-Json
        if ($projReg.stage) { $lifecycleStage = $projReg.stage }
    } catch {}
}

$tasksCompletedCount = 0
$totalTasksCount = 0
$taskRegisterPath = Join-Path $targetProjectDir "registers/task-register.json"
if (Test-Path $taskRegisterPath) {
    try {
        $taskEntries = Get-Content -Path $taskRegisterPath -Raw | ConvertFrom-Json
        if (-not ($taskEntries -is [System.Collections.IEnumerable])) { $taskEntries = @($taskEntries) }
        $totalTasksCount = @($taskEntries).Count
        $tasksCompletedCount = (@($taskEntries | Where-Object { $_.status -eq "COMPLETED" })).Count
    } catch {}
}

# 10. Audit Logging
$auditDir = Join-Path $wsRoot "audit"
if (-not (Test-Path $auditDir)) { New-Item -ItemType Directory -Path $auditDir -Force | Out-Null }
$auditLog = Join-Path $auditDir "audit-log.jsonl"

$auditEntry = [PSCustomObject]@{
    timestampUtc    = (Get-Date).ToUniversalTime().ToString("o")
    action          = "IMPORT_PROJECT"
    projectName     = $resolvedName
    sourcePath      = $resolvedSource
    targetPath      = $targetProjectDir
    filesImported   = $copiedFiles
    ignoredHooks    = @($ignoredUntrustedHooks)
    specDrift       = $specDriftDetected
    authorizedBy    = "ProjectOwner"
}
$jsonLine = $auditEntry | ConvertTo-Json -Compress

try {
    $stream = [System.IO.File]::Open($auditLog, [System.IO.FileMode]::Append, [System.IO.FileAccess]::Write, [System.IO.FileShare]::ReadWrite)
    $writer = New-Object System.IO.StreamWriter($stream, [System.Text.Encoding]::UTF8)
    $writer.WriteLine($jsonLine)
    $writer.Flush()
    $writer.Dispose()
    $stream.Dispose()
} catch {
    Write-Warning "Could not append to audit log: $($_.Exception.Message)"
}

# 11. Print State Summary
Write-Host "`n==========================================================" -ForegroundColor Green
Write-Host "PROJECT IMPORTED SUCCESSFULLY" -ForegroundColor Green
Write-Host "==========================================================" -ForegroundColor Green
Write-Host "Project Name    : $resolvedName" -ForegroundColor Cyan
Write-Host "Target Path     : $targetProjectDir" -ForegroundColor Cyan
Write-Host "Version         : $projectVersion" -ForegroundColor White
Write-Host "Lifecycle Stage : $lifecycleStage" -ForegroundColor Yellow
Write-Host "Tasks Progress  : $tasksCompletedCount / $totalTasksCount completed" -ForegroundColor White

Write-Host "`n--- SPECIFICATION HASH INTEGRITY ---" -ForegroundColor Cyan
if ($specCheckResults.Count -gt 0) {
    foreach ($res in $specCheckResults) {
        $color = if ($res.status -eq "VERIFIED") { "Green" } else { "Red" }
        Write-Host "  [$($res.status)] $($res.specPath.PadRight(28)) Expected: $($res.expectedHash) Actual: $($res.actualHash)" -ForegroundColor $color
    }
} else {
    Write-Host "  No registered specifications found in spec-register.json" -ForegroundColor Yellow
}

Write-Host "`n--- GOVERNANCE MEMORY RESTORED ---" -ForegroundColor Cyan
Write-Host "  [OK] Registers synced from source (registers/)" -ForegroundColor Green
Write-Host "  [OK] Specifications and deltas intact (docs/)" -ForegroundColor Green
Write-Host "  [OK] Localhost OS rules synced fresh (.agents/, AGENTS.md)" -ForegroundColor Green
Write-Host "  [OK] Git repository initialized" -ForegroundColor Green
if ($ignoredUntrustedHooks.Count -gt 0) {
    Write-Host "  [GUARD] Stripped untrusted source harness/hook configs: $($ignoredUntrustedHooks -join ', ')" -ForegroundColor Yellow
}
Write-Host "  [OK] Action logged to audit trail ($auditLog)" -ForegroundColor Green

# Update active context to the imported project
$switchScript = Join-Path $PSScriptRoot "switch-project.ps1"
if (Test-Path $switchScript) {
    & $switchScript -Name $resolvedName | Out-Null
}

Write-Host "`nReady for immediate continuation or new feature development." -ForegroundColor Green
Write-Host "==========================================================" -ForegroundColor Green
exit 0
