# scripts/switch-project.ps1
# Switches the active project context in .agents/active-context.json.
# Prevents cross-project command collisions and ambiguous target guessing.
param(
    [Parameter(Mandatory=$true, Position=0)][string]$Name,
    [switch]$Json
)

$wsRoot = Split-Path -Parent $PSScriptRoot
$projectsDir = [System.IO.Path]::GetFullPath((Join-Path $wsRoot "projects"))

# 1. Guard against empty name
if ([string]::IsNullOrWhiteSpace($Name)) {
    Write-Error "Project name cannot be empty."
    exit 1
}

$trimmedName = $Name.Trim()

# 2. Strict character check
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

# 4. Verify project exists
if (-not (Test-Path $targetDir)) {
    Write-Error "Project not found: $targetDir"
    exit 1
}

# 5. Atomic write to .agents/active-context.json
$agentsDir = Join-Path $wsRoot ".agents"
if (-not (Test-Path $agentsDir)) { New-Item -ItemType Directory -Path $agentsDir -Force | Out-Null }
$contextFile = Join-Path $agentsDir "active-context.json"

$contextData = [PSCustomObject]@{
    activeProject = $trimmedName
    updatedAtUtc  = (Get-Date).ToUniversalTime().ToString("o")
    updatedBy     = "switch-project.ps1"
}

$contextJson = $contextData | ConvertTo-Json -Depth 5
$tmpFile = "$contextFile.$PID.$([System.Guid]::NewGuid().ToString().Substring(0,8)).tmp"
try {
    [System.IO.File]::WriteAllText($tmpFile, $contextJson, [System.Text.Encoding]::UTF8)
    Move-Item -LiteralPath $tmpFile -Destination $contextFile -Force
} catch {
    Write-Error "Failed to update active project context: $($_.Exception.Message)"
    if (Test-Path $tmpFile) { Remove-Item -LiteralPath $tmpFile -Force -ErrorAction SilentlyContinue }
    exit 1
}

if ($Json) {
    Write-Output $contextJson
} else {
    Write-Host "Active project context successfully switched to '$trimmedName'." -ForegroundColor Green
}
exit 0
