# scripts/new-project.ps1
# Scaffolds a new, isolated project instance from templates/standard-project/
param(
    [Parameter(Mandatory=$true)][string]$Name
)

$wsRoot = Split-Path -Parent $PSScriptRoot
$templateDir = Join-Path $wsRoot "templates\standard-project"
$projectsDir = Join-Path $wsRoot "projects"
$targetDir = Join-Path $projectsDir $Name

if (-not (Test-Path $templateDir)) {
    Write-Error "Template directory not found: $templateDir"
    exit 1
}

if (Test-Path $targetDir) {
    Write-Error "Project already exists: $targetDir"
    exit 1
}

# Create project directory
New-Item -ItemType Directory -Path $targetDir -Force | Out-Null

# Copy template files recursively
Copy-Item -Path "$templateDir\*" -Destination $targetDir -Recurse -Force

# Initialize Git repository inside the new project without altering session CWD
if (Get-Command git -ErrorAction SilentlyContinue) {
    git -C $targetDir init -q
    git -C $targetDir config core.longpaths true
    Write-Host "Initialized local Git repository in $targetDir" -ForegroundColor Cyan
}

# Update active context to the newly created project
$switchScript = Join-Path $PSScriptRoot "switch-project.ps1"
if (Test-Path $switchScript) {
    & $switchScript -Name $Name | Out-Null
}

Write-Host "==========================================================" -ForegroundColor Green
Write-Host "NEW PROJECT INSTANTIATED SUCCESSFULLY" -ForegroundColor Green
Write-Host "Project Name : $Name" -ForegroundColor Cyan
Write-Host "Location     : $targetDir" -ForegroundColor Cyan
Write-Host "Ready for Stage 1 (Idea Discovery & PRD Elicitation)" -ForegroundColor Green
Write-Host "==========================================================" -ForegroundColor Green
