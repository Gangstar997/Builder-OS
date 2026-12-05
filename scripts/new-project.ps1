# scripts/new-project.ps1
# Scaffolds a new, isolated project instance from templates/standard-project/
# and enforces the Startup GitHub Remote Connection Gate check.
param(
    [Parameter(Mandatory=$true)][string]$Name,
    [string]$RepoUrl,
    [switch]$SkipGitHubPrompt
)

$wsRoot = Split-Path -Parent $PSScriptRoot
$templateDir = Join-Path $wsRoot "templates/standard-project"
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
Copy-Item -Path (Join-Path $templateDir "*") -Destination $targetDir -Recurse -Force

$gitAvailable = [bool](Get-Command git -ErrorAction SilentlyContinue)
$ghAvailable = [bool](Get-Command gh -ErrorAction SilentlyContinue)
$ghAuthenticated = $false

# Initialize Git repository inside the new project without altering session CWD
if ($gitAvailable) {
    git -C $targetDir init -b main -q 2>$null
    if ($LASTEXITCODE -ne 0) {
        git -C $targetDir init -q
        git -C $targetDir checkout -B main -q 2>$null
    }
    git -C $targetDir config core.longpaths true
    Write-Host "Initialized local Git repository in $targetDir" -ForegroundColor Cyan
}

if ($ghAvailable) {
    & gh auth status *> $null
    if ($LASTEXITCODE -eq 0) {
        $ghAuthenticated = $true
    }
}

function Get-OriginRemoteStatus([string]$ProjDir) {
    if ($gitAvailable -and (Test-Path (Join-Path $ProjDir ".git"))) {
        $url = (& git -C $ProjDir remote get-url origin 2>$null)
        if ($LASTEXITCODE -eq 0 -and -not [string]::IsNullOrWhiteSpace("$url")) {
            return "CONNECTED: $("$url".Trim())"
        }
    }
    return "NOT_CONNECTED"
}

function Push-InitialBaseline([string]$ProjDir) {
    if (-not $gitAvailable) { return }
    & git -C $ProjDir rev-parse --verify HEAD *> $null
    if ($LASTEXITCODE -ne 0) {
        git -C $ProjDir add -A | Out-Null
        git -C $ProjDir commit -m "chore: initial project baseline" -q
    }
    git -C $ProjDir push -u origin main 2>&1 | Out-Host
}

if (-not [string]::IsNullOrWhiteSpace($RepoUrl) -and $gitAvailable) {
    $trimmedUrl = $RepoUrl.Trim()
    & git -C $targetDir remote get-url origin *> $null
    if ($LASTEXITCODE -eq 0) {
        git -C $targetDir remote set-url origin $trimmedUrl
    } else {
        git -C $targetDir remote add origin $trimmedUrl
    }
    Push-InitialBaseline $targetDir
}

$remoteStatus = Get-OriginRemoteStatus $targetDir
$isInteractive = (-not $SkipGitHubPrompt) -and (-not [Console]::IsInputRedirected) -and [Environment]::UserInteractive -and ($Name -notlike "_test_*")

if ($gitAvailable -and ($remoteStatus -eq "NOT_CONNECTED")) {
    Write-Host "`n----------------------------------------------------------" -ForegroundColor Yellow
    Write-Host "GITHUB REMOTE CONNECTION GATE (REQUIRED BEFORE GATE 1)" -ForegroundColor Yellow
    Write-Host "Why BuilderOS requires connecting a GitHub repository upfront:" -ForegroundColor White
    Write-Host "  1. Immutable Version History: Locked PRD/Architecture hashes, DELTA changes, and passing TDD milestones are backed up safely." -ForegroundColor Gray
    Write-Host "  2. Disaster & Crash Protection: Prevents loss of code, registers, or audit trails across machines or session resets." -ForegroundColor Gray
    Write-Host "----------------------------------------------------------" -ForegroundColor Yellow

    if ($isInteractive) {
        if ($ghAuthenticated) {
            $choice = Read-Host "Enter empty GitHub repo URL, type 'auto' to create/link via gh, or press Enter to defer"
            if ($choice -eq "auto") {
                git -C $targetDir add -A | Out-Null
                git -C $targetDir commit -m "chore: initial project baseline" -q
                & gh repo create $Name --private --source $targetDir --remote origin --push
                $remoteStatus = Get-OriginRemoteStatus $targetDir
            } elseif (-not [string]::IsNullOrWhiteSpace($choice)) {
                git -C $targetDir remote add origin $choice.Trim()
                Push-InitialBaseline $targetDir
                $remoteStatus = Get-OriginRemoteStatus $targetDir
            }
        } else {
            $urlInput = Read-Host "Enter empty GitHub repository URL (e.g. https://github.com/<user>/$Name.git) or press Enter to defer"
            if (-not [string]::IsNullOrWhiteSpace($urlInput)) {
                git -C $targetDir remote add origin $urlInput.Trim()
                Push-InitialBaseline $targetDir
                $remoteStatus = Get-OriginRemoteStatus $targetDir
            }
        }
    }
}

# Update active context to the newly created project
$switchScript = Join-Path $PSScriptRoot "switch-project.ps1"
if (Test-Path $switchScript) {
    & $switchScript -Name $Name | Out-Null
}

Write-Host "==========================================================" -ForegroundColor Green
Write-Host "NEW PROJECT INSTANTIATED SUCCESSFULLY" -ForegroundColor Green
Write-Host "Project Name  : $Name" -ForegroundColor Cyan
Write-Host "Location      : $targetDir" -ForegroundColor Cyan
Write-Host "GitHub Remote : $remoteStatus" -ForegroundColor $(if ($remoteStatus -eq "NOT_CONNECTED") { "Yellow" } else { "Green" })
Write-Host "Ready for Stage 1 (Idea Discovery & PRD Elicitation)" -ForegroundColor Green
Write-Host "==========================================================" -ForegroundColor Green
