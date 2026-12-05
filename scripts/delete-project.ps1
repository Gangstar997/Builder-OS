# scripts/delete-project.ps1
# Deletes a project under projects/<project-name> with path traversal guards,
# pre-deletion summary, Project Owner confirmation, and audit logging.
param(
    [Parameter(Mandatory=$true, Position=0)][string]$Name,
    [switch]$Force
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
    Write-Error "Security Violation: Project name '$trimmedName' contains invalid characters or path traversal elements. Only alphanumeric, hyphen, and underscore characters are permitted."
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

# 5. File summary and sizing
$allFiles = Get-ChildItem -Path $targetDir -Recurse -Force -ErrorAction SilentlyContinue
$fileCount = ($allFiles | Where-Object { -not $_.PSIsContainer }).Count
$dirCount = ($allFiles | Where-Object { $_.PSIsContainer }).Count
$totalBytes = ($allFiles | Where-Object { -not $_.PSIsContainer } | Measure-Object -Property Length -Sum).Sum
if ($null -eq $totalBytes) { $totalBytes = 0 }
$sizeKb = [Math]::Round($totalBytes / 1KB, 2)

Write-Host "==========================================================" -ForegroundColor Yellow
Write-Host "PROJECT DELETION REQUEST" -ForegroundColor Yellow
Write-Host "Project Name : $trimmedName" -ForegroundColor Cyan
Write-Host "Target Path  : $targetDir" -ForegroundColor Cyan
Write-Host "Total Files  : $fileCount" -ForegroundColor White
Write-Host "Directories  : $dirCount" -ForegroundColor White
Write-Host "Total Size   : $sizeKb KB" -ForegroundColor White
Write-Host "==========================================================" -ForegroundColor Yellow

# 6. Confirmation check
if (-not $Force) {
    $response = Read-Host "Are you sure you want to permanently delete this project? (Type 'YES' to confirm)"
    if ($response -ne "YES") {
        Write-Host "Deletion aborted by user." -ForegroundColor Yellow
        exit 0
    }
}

# 7. Safe Deletion (with ReadOnly attribute stripping and retry loop for Windows file locks)
$deletedSuccessfully = $false
$lastDeleteError = $null

for ($attempt = 1; $attempt -le 3; $attempt++) {
    try {
        # Strip ReadOnly attributes recursively so .git objects and read-only files can be removed
        Get-ChildItem -Path $targetDir -Recurse -Force -ErrorAction SilentlyContinue | ForEach-Object {
            if ($_.Attributes -band [System.IO.FileAttributes]::ReadOnly) {
                $_.Attributes = $_.Attributes -bxor [System.IO.FileAttributes]::ReadOnly
            }
        }
        
        [System.IO.Directory]::Delete($targetDir, [bool]1)
        if (-not (Test-Path $targetDir)) {
            $deletedSuccessfully = $true
            break
        }
    } catch {
        $lastDeleteError = $_.Exception.Message
        try {
            Remove-Item -LiteralPath $targetDir -Recurse -Force -ErrorAction SilentlyContinue
            if (-not (Test-Path $targetDir)) {
                $deletedSuccessfully = $true
                break
            }
        } catch {
            $lastDeleteError = $_.Exception.Message
        }
        Start-Sleep -Milliseconds 200
    }
}

if (-not $deletedSuccessfully -or (Test-Path $targetDir)) {
    Write-Error "Failed to delete project directory after multiple attempts: $lastDeleteError"
    exit 1
}

# 8. Append to audit log
$auditDir = Join-Path $wsRoot "audit"
if (-not (Test-Path $auditDir)) { New-Item -ItemType Directory -Path $auditDir -Force | Out-Null }
$auditLog = Join-Path $auditDir "audit-log.jsonl"

$auditEntry = [PSCustomObject]@{
    timestampUtc   = (Get-Date).ToUniversalTime().ToString("o")
    action         = "DELETE_PROJECT"
    projectName    = $trimmedName
    path           = $targetDir
    filesDeleted   = $fileCount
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
} catch {
    Write-Warning "Could not append to audit log: $($_.Exception.Message)"
}

# 9. Clear active context if deleted project was active
$contextFile = Join-Path $wsRoot ".agents/active-context.json"
if (Test-Path $contextFile) {
    try {
        $ctx = Get-Content -Path $contextFile -Raw | ConvertFrom-Json
        if ($ctx.activeProject -eq $trimmedName) {
            $remaining = Get-ChildItem -Path $projectsDir -Directory
            $newActive = if ($remaining.Count -gt 0) { $remaining[0].Name } else { $null }
            $newCtxData = [PSCustomObject]@{
                activeProject = $newActive
                updatedAtUtc  = (Get-Date).ToUniversalTime().ToString("o")
                updatedBy     = "delete-project.ps1"
            }
            $tmpFile = "$contextFile.$PID.$([System.Guid]::NewGuid().ToString().Substring(0,8)).tmp"
            [System.IO.File]::WriteAllText($tmpFile, ($newCtxData | ConvertTo-Json -Depth 5), [System.Text.Encoding]::UTF8)
            Move-Item -LiteralPath $tmpFile -Destination $contextFile -Force
        }
    } catch {}
}

Write-Host "Project '$trimmedName' successfully deleted." -ForegroundColor Green
Write-Host "Action recorded in audit trail ($auditLog)." -ForegroundColor Green
exit 0
