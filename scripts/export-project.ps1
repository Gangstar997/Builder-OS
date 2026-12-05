# scripts/export-project.ps1
# Exports a complete, portable copy of a project preserving governance memory
# (docs, registers, audit) and generating an export-manifest.json.
param(
    [Parameter(Position=0)][string]$Name,
    [Parameter(Mandatory=$true, Position=1)][string]$Destination,
    [switch]$Force
)

$wsRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot "harness-lib.ps1")
$projectsDir = [System.IO.Path]::GetFullPath((Join-Path $wsRoot "projects"))

# 1. Resolve project name (via active-context.json or explicit selection)
if ([string]::IsNullOrWhiteSpace($Name)) {
    if (-not (Test-Path $projectsDir)) {
        Write-Error "No projects directory found at $projectsDir."
        exit 1
    }

    # Priority 1: Check active-context.json
    $contextFile = Join-Path $wsRoot ".agents\active-context.json"
    $activeProj = $null
    if (Test-Path $contextFile) {
        try {
            $ctx = Get-Content -Path $contextFile -Raw | ConvertFrom-Json
            if ($ctx.activeProject -and (Test-Path (Join-Path $projectsDir $ctx.activeProject.Trim()))) {
                $activeProj = $ctx.activeProject.Trim()
            }
        } catch {}
    }

    if ($activeProj) {
        $Name = $activeProj
        Write-Host "No project name specified. Using active project: '$Name'" -ForegroundColor Cyan
    } else {
        $candidates = @(Get-ChildItem -Path $projectsDir -Directory)
        if ($candidates.Count -eq 0) {
            Write-Error "No active projects found under $projectsDir to export."
            exit 1
        }
        if ($candidates.Count -eq 1) {
            $Name = $candidates[0].Name
            Write-Host "No project name specified. Auto-detected sole project: '$Name'" -ForegroundColor Cyan
        } else {
            Write-Error "Ambiguous Project Selection: Multiple projects exist in projects/ ($($candidates.Name -join ', ')). Please specify -Name <project-name> or switch active context using switch-project.ps1."
            exit 1
        }
    }
}

$trimmedName = $Name.Trim()

# 2. Strict character validation
if ($trimmedName -notmatch '^[a-zA-Z0-9_\-]+$') {
    Write-Error "Security Violation: Project name '$trimmedName' contains invalid characters or path traversal elements."
    exit 1
}

# 3. Source path verification
$sourceDir = [System.IO.Path]::GetFullPath((Join-Path $projectsDir $trimmedName))
$prefix = $projectsDir
if (-not $prefix.EndsWith([System.IO.Path]::DirectorySeparatorChar.ToString())) {
    $prefix += [System.IO.Path]::DirectorySeparatorChar
}

if (-not $sourceDir.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase) -or $sourceDir -eq $projectsDir) {
    Write-Error "Security Violation: Source project path escapes the designated projects directory."
    exit 1
}

if (-not (Test-Path $sourceDir)) {
    Write-Error "Source project not found: $sourceDir"
    exit 1
}

# 4. Destination validation
if ([string]::IsNullOrWhiteSpace($Destination)) {
    Write-Error "Destination folder path must be specified."
    exit 1
}

$resolvedDestBase = [System.IO.Path]::GetFullPath($Destination)

# Ensure destination is not inside source directory
$sourcePrefix = $sourceDir
if (-not $sourcePrefix.EndsWith([System.IO.Path]::DirectorySeparatorChar.ToString())) {
    $sourcePrefix += [System.IO.Path]::DirectorySeparatorChar
}

if ($resolvedDestBase.StartsWith($sourcePrefix, [System.StringComparison]::OrdinalIgnoreCase) -or $resolvedDestBase -eq $sourceDir) {
    Write-Error "Security Violation: Destination path '$resolvedDestBase' cannot be inside or equal to the source project directory."
    exit 1
}

$exportTarget = [System.IO.Path]::GetFullPath((Join-Path $resolvedDestBase $trimmedName))

# If export target already exists, check Force
if (Test-Path $exportTarget) {
    if (-not $Force) {
        $confirm = Read-Host "Target export directory '$exportTarget' already exists. Overwrite? (Type 'YES' to confirm)"
        if ($confirm -ne "YES") {
            Write-Host "Export aborted by user." -ForegroundColor Yellow
            exit 0
        }
    }
} else {
    New-Item -ItemType Directory -Path $exportTarget -Force | Out-Null
}

# 5. Structure Preparation
# We create two distinct subdirectories under $exportTarget:
# - 'release/': Clean, runnable project code and assets (src/, data/, package.json, etc.) ready for hosting with ZERO OS files
# - '<project-name>/': OS-required governance bundle (docs/, registers/, audit/, etc.) preventing naming collisions
$releaseDir = Join-Path $exportTarget "release"
$osBundleDir = Join-Path $exportTarget $trimmedName

New-Item -ItemType Directory -Path $releaseDir -Force | Out-Null
New-Item -ItemType Directory -Path $osBundleDir -Force | Out-Null

$osFileNames = Get-HarnessExportExclusions -WsRoot $wsRoot
$machineSpecificNames = @(".git", "node_modules")

Write-Host "==========================================================" -ForegroundColor Green
Write-Host "PROJECT EXPORT STARTED (SEPARATED HOSTING & OS GOVERNANCE)" -ForegroundColor Green
Write-Host "Project Name : $trimmedName" -ForegroundColor Cyan
Write-Host "Source Path  : $sourceDir" -ForegroundColor Cyan
Write-Host "Export Root  : $exportTarget" -ForegroundColor Cyan
Write-Host "Hosting Code : $releaseDir (zero OS governance files)" -ForegroundColor White
Write-Host "OS State     : $osBundleDir (docs/, registers/, audit/)" -ForegroundColor White
Write-Host "==========================================================" -ForegroundColor Green

# 6. Perform Segregated Copying
$releaseFilesCount = 0
$osFilesCount = 0
$items = Get-ChildItem -Path $sourceDir -Force

foreach ($item in $items) {
    if ($machineSpecificNames -contains $item.Name) {
        continue
    }

    if ($osFileNames -contains $item.Name) {
        $destPath = Join-Path $osBundleDir $item.Name
        if ($item.PSIsContainer) {
            Copy-Item -Path $item.FullName -Destination $destPath -Recurse -Force
            $count = @(Get-ChildItem -Path $destPath -Recurse -File -Force -ErrorAction SilentlyContinue).Count
            $osFilesCount += $count
        } else {
            Copy-Item -Path $item.FullName -Destination $destPath -Force
            $osFilesCount++
        }
    } else {
        $destPath = Join-Path $releaseDir $item.Name
        if ($item.PSIsContainer) {
            Copy-Item -Path $item.FullName -Destination $destPath -Recurse -Force
            $count = @(Get-ChildItem -Path $destPath -Recurse -File -Force -ErrorAction SilentlyContinue).Count
            $releaseFilesCount += $count
        } else {
            Copy-Item -Path $item.FullName -Destination $destPath -Force
            $releaseFilesCount++
        }
    }
}

# 7. Extract Project Metadata & Spec Hashes for export-manifest.json
$projectVersion = "1.0.0"
$packageJsonPath = Join-Path $sourceDir "package.json"
if (Test-Path $packageJsonPath) {
    try {
        $pkg = Get-Content -Path $packageJsonPath -Raw | ConvertFrom-Json
        if ($pkg.version) { $projectVersion = $pkg.version }
    } catch {}
}

$lifecycleStage = "ACTIVE"
$projectRegisterPath = Join-Path $sourceDir "registers\project-register.json"
if (Test-Path $projectRegisterPath) {
    try {
        $projReg = Get-Content -Path $projectRegisterPath -Raw | ConvertFrom-Json
        if ($projReg.stage) { $lifecycleStage = $projReg.stage }
    } catch {}
}

$tasksCompletedCount = 0
$totalTasksCount = 0
$taskRegisterPath = Join-Path $sourceDir "registers\task-register.json"
if (Test-Path $taskRegisterPath) {
    try {
        $taskEntries = Get-Content -Path $taskRegisterPath -Raw | ConvertFrom-Json
        if (-not ($taskEntries -is [System.Collections.IEnumerable])) { $taskEntries = @($taskEntries) }
        $totalTasksCount = @($taskEntries).Count
        $tasksCompletedCount = (@($taskEntries | Where-Object { $_.status -eq "COMPLETED" })).Count
    } catch {}
}

$lockedSpecHashes = [PSCustomObject]@{}
$specRegisterPath = Join-Path $sourceDir "registers\spec-register.json"
if (Test-Path $specRegisterPath) {
    try {
        $specEntries = Get-Content -Path $specRegisterPath -Raw | ConvertFrom-Json
        if (-not ($specEntries -is [System.Collections.IEnumerable])) { $specEntries = @($specEntries) }
        foreach ($entry in $specEntries) {
            if ($entry.specPath -and $entry.documentSha256) {
                $lockedSpecHashes | Add-Member -MemberType NoteProperty -Name $entry.specPath -Value $entry.documentSha256 -Force
            }
        }
    } catch {}
}

# 8. Generate export-manifest.json & README.md
$manifest = [PSCustomObject]@{
    manifestVersion    = "1.0.0"
    exportTimestampUtc = (Get-Date).ToUniversalTime().ToString("o")
    projectName        = $trimmedName
    version            = $projectVersion
    lifecycleStage     = $lifecycleStage
    bundleStructure    = [PSCustomObject]@{
        hostingCode  = "release"
        osGovernance = $trimmedName
    }
    tasksSummary       = [PSCustomObject]@{
        completed = $tasksCompletedCount
        total     = $totalTasksCount
    }
    lockedSpecHashes   = $lockedSpecHashes
}

$manifestJson = $manifest | ConvertTo-Json -Depth 5

# Write manifest to export root and inside project OS bundle
$rootManifestPath = Join-Path $exportTarget "export-manifest.json"
$osManifestPath = Join-Path $osBundleDir "export-manifest.json"
Set-Content -Path $rootManifestPath -Value $manifestJson -Encoding UTF8
Set-Content -Path $osManifestPath -Value $manifestJson -Encoding UTF8

# Write explanatory README.md at export root
$readmeContent = @"
# Export Bundle: $trimmedName

This export bundle separates clean runnable code for hosting from complete Organization OS governance memory.

## Directory Structure
- **``release/``**: Clean runnable project code and assets (e.g., ``src/``, ``data/``, ``package.json``, etc.) ready for hosting. Contains **zero** OS governance files, PRDs, hashes, or internal registers.
- **``$trimmedName/``**: Organization OS governance bundle (``docs/`` including PRD/architecture/ADRs, ``registers/``, ``audit/``, and cryptographic baseline hashes). Retains project-specific naming to eliminate generic bundle collisions across multiple initiatives.
- **``export-manifest.json``**: Manifest recording project metadata, lifecycle stage, tasks summary, and cryptographic SHA-256 spec hashes.

## Usage
- **For Hosting / Deployment:** Deploy the contents of ``release/`` directly to your production or test environment.
- **For OS Re-Import / Continuation:** In your Organization OS workspace, run:
  ``powershell -File scripts/import-project.ps1 -Source "<path-to-this-bundle>"``
  *(Or point directly to ``<path-to-this-bundle>/$trimmedName`` to restore or update governance memory).*
"@
$readmePath = Join-Path $exportTarget "README.md"
Set-Content -Path $readmePath -Value $readmeContent -Encoding UTF8

$totalExportedFiles = $releaseFilesCount + $osFilesCount + 3

# 9. Audit Logging
$auditDir = Join-Path $wsRoot "audit"
if (-not (Test-Path $auditDir)) { New-Item -ItemType Directory -Path $auditDir -Force | Out-Null }
$auditLog = Join-Path $auditDir "audit-log.jsonl"

$auditEntry = [PSCustomObject]@{
    timestampUtc    = (Get-Date).ToUniversalTime().ToString("o")
    action          = "EXPORT_PROJECT"
    projectName     = $trimmedName
    sourcePath      = $sourceDir
    destinationPath = $exportTarget
    filesExported   = $totalExportedFiles
    manifest        = "export-manifest.json"
    bundleStructure = @{ hosting = "release"; os = $trimmedName }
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

Write-Host "PROJECT EXPORT COMPLETED SUCCESSFULLY" -ForegroundColor Green
Write-Host "Exported to $exportTarget" -ForegroundColor Cyan
Write-Host "  - Hosting Code (release/)  : $releaseFilesCount files" -ForegroundColor White
Write-Host "  - OS State ($trimmedName/) : $osFilesCount files" -ForegroundColor White
Write-Host "Generated export-manifest.json and README.md with locked spec hashes." -ForegroundColor Cyan
Write-Host "Action recorded in audit trail ($auditLog)." -ForegroundColor Green
exit 0
