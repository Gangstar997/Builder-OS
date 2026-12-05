# scripts/setup-harness.ps1
# Data-driven harness auto-detector and setup generator powered by .agents/harness-plan.json.
param(
    [string[]]$Tool = @("auto"),
    [string]$CustomName,
    [string]$TargetDir,
    [ValidateSet("auto", "windows", "posix")][string]$TargetOS = "auto",
    [switch]$DetectOnly,
    [switch]$DryRun,
    [switch]$NoWritePlan,
    [switch]$SkipCliLookup,
    [switch]$Json
)

$wsRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot "harness-lib.ps1")

$planPath = Join-Path $wsRoot ".agents/harness-plan.json"
$plan = Get-HarnessPlan -WsRoot $wsRoot
if (-not $plan) {
    Write-Error "Cannot load valid data plan at '$planPath'."
    exit 1
}

$resolvedTarget = if ([string]::IsNullOrWhiteSpace($TargetDir)) {
    [System.IO.Path]::GetFullPath($wsRoot)
} else {
    [System.IO.Path]::GetFullPath($TargetDir)
}

if (-not (Test-Path -LiteralPath $resolvedTarget)) {
    if ($DryRun) {
        Write-Host "[DRY-RUN] Target directory would be created: $resolvedTarget" -ForegroundColor Yellow
    } else {
        New-Item -ItemType Directory -Path $resolvedTarget -Force | Out-Null
    }
}

$isHostTarget = $resolvedTarget.Equals([System.IO.Path]::GetFullPath($wsRoot), [System.StringComparison]::OrdinalIgnoreCase)
if (-not $isHostTarget) { $NoWritePlan = $true }

if (-not [string]::IsNullOrWhiteSpace($CustomName)) {
    $CustomName = $CustomName.Trim()
    if ($CustomName -notmatch '^[a-zA-Z0-9_\-]+$') {
        Write-Error "Security Violation: CustomName '$CustomName' may only contain alphanumeric, hyphen, and underscore characters."
        exit 1
    }
}

function Write-Utf8Atomic {
    param([string]$FilePath, [string]$Text)
    $parent = Split-Path -Parent $FilePath
    if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
    $tmp = "$FilePath.$PID.$([System.Guid]::NewGuid().ToString().Substring(0,8)).tmp"
    try {
        [System.IO.File]::WriteAllText($tmp, $Text, (New-Object System.Text.UTF8Encoding($false)))
        Move-Item -LiteralPath $tmp -Destination $FilePath -Force
    } finally {
        if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue }
    }
}

function New-InstructionContent {
    param([string]$HarnessId, $Profile, [string]$EffectiveName)
    $titleName = if ($EffectiveName) { $EffectiveName } else { $Profile.displayName }
    $hookBadge = switch ($Profile.hookMode) {
        "native-pre-post" { "Deterministic Pre/Post Hook Blocking Active" }
        "cli-bridge"      { "CLI Bridge Mediation (No native editor PreToolUse block; run checks through scripts/verify-approval.ps1)" }
        default           { "Rule-Only Mode (Advisory instructions ONLY; no native PreToolUse blocking)" }
    }
    $shellTools = if ($Profile.toolMap.shell_exec.Count -gt 0) { $Profile.toolMap.shell_exec -join ", " } else { "(none mapped - fail-closed)" }
    $writeTools = if ($Profile.toolMap.file_write.Count -gt 0) { $Profile.toolMap.file_write -join ", " } else { "(none mapped - fail-closed)" }
    $editTools  = if ($Profile.toolMap.file_edit.Count -gt 0) { $Profile.toolMap.file_edit -join ", " } else { "(none mapped - fail-closed)" }

    return @"
# Builder OS — Harness Instructions ($titleName)

> **Harness ID:** ``$HarnessId`` | **Enforcement Mode:** ``$($Profile.hookMode)`` ($hookBadge)  
> **Capability Scope:** $($Profile.capabilities.notes)

## Mandatory Core Governance Protocol (v2.0.0)

1. **Human Authority & Role Separation:** The human user is the **Project Owner (PO)**. Respect ``PROPOSE`` vs. ``EXECUTE`` boundaries and preserve independent ``adversarial-critic`` and ``security-auditor`` findings without suppression.
2. **State & Isolation:** Reconstruct project state from ``registers/`` via ``pwsh -File scripts/status-project.ps1`` (or ``powershell -File scripts/status-project.ps1`` on Windows PS 5.1); isolate new software initiatives under ``projects/<name>/`` via ``scripts/new-project.ps1``.
3. **Gates ``0``–``5`` & Spec Locks:**
   - **Gate 0 (``/study``):** Never edit external/imported code without explicit PO Study Permission + ``scripts/study-project.ps1``.
   - **Gate 1–2 (``docs/01-prd.md``, ``docs/02-architecture.md``):** Complete multi-round Rule 14 clarity (Plain-Language + ``[Tech: ...]``, dynamic ``N`` options + Custom) before locking spec SHA-256 hashes.
   - **Gate 3 (``src/`` writes):** Requires an active, non-expired token in ``registers/approval-register.json`` issued via ``scripts/grant-approval.ps1`` matching current spec SHA-256.
   - **Gate 4 (Shell Guard):** Escalate destructive/external commands (``git push``, ``npm publish``, ``rm -rf``, ``rmdir /s``, etc.) for explicit PO authorization.
   - **Gate 5 (Export):** Separate clean ``release/`` output from governance memory via ``scripts/export-project.ps1``.
4. **Control-Plane Protection:** Never modify ``.agents/hooks.json``, ``.agents/harness-plan.json``, ``.claude/settings.json``, ``scripts/``, or ``registers/`` without explicit PO authorization.

## Harness Mapping (From ``.agents/harness-plan.json``)
- **Tool Categories:** ``shell_exec=[$shellTools]`` | ``file_write=[$writeTools]`` | ``file_edit=[$editTools]``
- **Abstract Model Tiers:** ``reasoning=$($Profile.modelTiers.reasoning)`` | ``fast=$($Profile.modelTiers.fast)``
- **Governance CLI Scripts (Canonical Bridge — use ``pwsh`` on macOS/Linux/PS7+ or ``powershell`` on Windows PS 5.1):**
  - Pre-check: ``pwsh -NoProfile -File ./scripts/verify-approval.ps1``
  - Post-audit: ``pwsh -NoProfile -File ./scripts/audit-action.ps1``
  - Status / Export / Import: ``scripts/status-project.ps1``, ``scripts/export-project.ps1``, ``scripts/import-project.ps1``
"@
}

function New-HookConfigContent {
    param([string]$HarnessId, $Profile, [string]$DestPath, [string]$RootForScripts, [string]$OsMode)
    $fmt = $Profile.hookConfig.format
    $normScriptsRoot = $RootForScripts.Replace('\', '/').TrimEnd('/')
    $isWin = if ($OsMode -eq "windows") { $true } elseif ($OsMode -eq "posix") { $false } else {
        ($PSVersionTable.PSEdition -eq 'Desktop') -or $IsWindows -or ($env:OS -eq 'Windows_NT')
    }

    if ($isWin) {
        $psExe = Get-PowerShellExecutable
        $psLeaf = Split-Path -Leaf $psExe
        if ($psLeaf -match '^pwsh') {
            $preCmd  = "`"$psExe`" -NoProfile -File `"$normScriptsRoot/scripts/verify-approval.ps1`""
            $postCmd = "`"$psExe`" -NoProfile -File `"$normScriptsRoot/scripts/audit-action.ps1`""
        } else {
            $preCmd  = "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$normScriptsRoot/scripts/verify-approval.ps1`""
            $postCmd = "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$normScriptsRoot/scripts/audit-action.ps1`""
        }
    } else {
        $preCmd  = "sh `"$normScriptsRoot/scripts/invoke-hook.sh`" verify-approval.ps1"
        $postCmd = "sh `"$normScriptsRoot/scripts/invoke-hook.sh`" audit-action.ps1"
    }

    if ($fmt -eq "claude-settings") {
        $matcherTools = @($Profile.toolMap.shell_exec + $Profile.toolMap.file_write + $Profile.toolMap.file_edit) -join "|"
        $settingsObj = [ordered]@{}
        if (Test-Path -LiteralPath $DestPath) {
            try {
                $existing = Get-Content -LiteralPath $DestPath -Raw -Encoding UTF8 | ConvertFrom-Json
                foreach ($p in $existing.PSObject.Properties) { $settingsObj[$p.Name] = $p.Value }
            } catch {}
        }
        $settingsObj["hooks"] = [ordered]@{
            PreToolUse = @(
                [ordered]@{
                    matcher = $matcherTools
                    hooks   = @(@{ type = "command"; command = $preCmd; timeout = 15 })
                }
            )
            PostToolUse = @(
                [ordered]@{
                    matcher = "*"
                    hooks   = @(@{ type = "command"; command = $postCmd; timeout = 10 })
                }
            )
        }
        return ($settingsObj | ConvertTo-Json -Depth 10)
    }

    if ($fmt -eq "cli-bridge-manifest") {
        $manifest = [ordered]@{
            schemaVersion   = "2.0.0"
            harnessId       = $HarnessId
            hookMode        = $Profile.hookMode
            preToolBlocking = [bool]$Profile.capabilities.preToolBlocking
            postToolAudit   = [bool]$Profile.capabilities.postToolAudit
            bridgeCommands  = [ordered]@{
                preApproval = "scripts/verify-approval.ps1"
                postAudit   = "scripts/audit-action.ps1"
                grantToken  = "scripts/grant-approval.ps1"
                status      = "scripts/status-project.ps1"
            }
            toolMap = $Profile.toolMap
        }
        return ($manifest | ConvertTo-Json -Depth 8)
    }

    return $null
}

# 1. Auto-detect installed/present harnesses
$detected = @(Get-DetectedHarnesses -WsRoot $resolvedTarget -Plan $plan -SkipCliLookup:$SkipCliLookup)
$detectedIds = @($detected | ForEach-Object { $_.id })

# 2. Resolve requested tool targets
$selectedIds = [System.Collections.Generic.List[string]]::new()
foreach ($t in $Tool) {
    $normT = "$t".Trim().ToLowerInvariant()
    if ($normT -eq "auto") {
        if ($detectedIds.Count -gt 0) {
            foreach ($did in $detectedIds) { if ($selectedIds -notcontains $did) { $selectedIds.Add($did) } }
        } else {
            if ($selectedIds -notcontains "antigravity") { $selectedIds.Add("antigravity") }
        }
    } elseif ($normT -eq "all") {
        foreach ($id in $plan.priorityOrder) {
            if ($id -ne "custom" -and ($selectedIds -notcontains $id)) { $selectedIds.Add($id) }
        }
    } else {
        if (-not ($plan.harnesses.PSObject.Properties.Name -contains $normT)) {
            Write-Warning "Unknown harness '$normT': falling back to fail-closed 'custom' rule-only template."
            if ([string]::IsNullOrWhiteSpace($CustomName) -and ($normT -match '^[a-zA-Z0-9_\-]+$')) {
                $CustomName = $normT
            }
            $normT = "custom"
        }
        if ($selectedIds -notcontains $normT) { $selectedIds.Add($normT) }
    }
}

$actions = [System.Collections.Generic.List[PSCustomObject]]::new()

if (-not $DetectOnly) {
    foreach ($id in $selectedIds) {
        $prof = $plan.harnesses.$id
        $effectiveName = if ($id -eq "custom" -and $CustomName) { $CustomName } else { $null }

        # Instruction Targets
        foreach ($tgt in $prof.instructionTargets) {
            $relTargetPath = if ($id -eq "custom" -and $CustomName) {
                ".$CustomName/BUILDER_OS_RULES.md"
            } else {
                "$($tgt.path)".Replace('\', '/')
            }
            $fullPath = Join-Path $resolvedTarget $relTargetPath
            $exists = Test-Path -LiteralPath $fullPath

            if ($tgt.preserveIfExists -and $exists) {
                $actions.Add([PSCustomObject]@{ harness = $id; file = $relTargetPath; status = "PRESERVED"; hookMode = $prof.hookMode })
                continue
            }
            $content = New-InstructionContent -HarnessId $id -Profile $prof -EffectiveName $effectiveName
            if ($DryRun) {
                $actions.Add([PSCustomObject]@{ harness = $id; file = $relTargetPath; status = "DRY_RUN_WRITE"; hookMode = $prof.hookMode })
            } else {
                Write-Utf8Atomic -FilePath $fullPath -Text $content
                $actions.Add([PSCustomObject]@{ harness = $id; file = $relTargetPath; status = "GENERATED"; hookMode = $prof.hookMode })
            }
        }

        # Hook / Bridge Config Targets
        if ($prof.hookConfig -and $prof.hookConfig.path) {
            $relHookPath = "$($prof.hookConfig.path)".Replace('\', '/')
            $fullHookPath = Join-Path $resolvedTarget $relHookPath
            $hookExists = Test-Path -LiteralPath $fullHookPath

            if ($prof.hookConfig.preserveIfExists -and $hookExists) {
                $actions.Add([PSCustomObject]@{ harness = $id; file = $relHookPath; status = "PRESERVED"; hookMode = $prof.hookMode })
                continue
            }
            $hookJson = New-HookConfigContent -HarnessId $id -Profile $prof -DestPath $fullHookPath -RootForScripts $wsRoot -OsMode $TargetOS
            if ($hookJson) {
                if ($DryRun) {
                    $actions.Add([PSCustomObject]@{ harness = $id; file = $relHookPath; status = "DRY_RUN_WRITE"; hookMode = $prof.hookMode })
                } else {
                    Write-Utf8Atomic -FilePath $fullHookPath -Text ($hookJson + "`n")
                    $actions.Add([PSCustomObject]@{ harness = $id; file = $relHookPath; status = "GENERATED"; hookMode = $prof.hookMode })
                }
            }
        }
    }
}

# Persist detection metadata on host data plan only when requested on workspace root
if (-not $DryRun -and -not $NoWritePlan -and $isHostTarget) {
    $plan.detectedHarnesses = @($detectedIds)
    $plan.lastDetectedAtUtc = (Get-Date).ToUniversalTime().ToString("o")
    if ($detectedIds.Count -gt 0 -and ($detectedIds -contains $plan.activeHarness)) {
        # Keep existing activeHarness
    } elseif ($detectedIds.Count -gt 0) {
        $plan.activeHarness = $detectedIds[0]
    }
    Write-Utf8Atomic -FilePath $planPath -Text (($plan | ConvertTo-Json -Depth 12) + "`n")
}

$result = [PSCustomObject]@{
    schemaVersion     = $plan.schemaVersion
    targetDir         = $resolvedTarget
    detectOnly        = [bool]$DetectOnly
    dryRun            = [bool]$DryRun
    detectedHarnesses = @($detected)
    selectedTools     = @($selectedIds)
    actions           = @($actions)
}

if ($Json) {
    $result | ConvertTo-Json -Depth 10
    exit 0
}

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "BUILDER OS HARNESS AUTO-DETECT & SETUP ($($plan.schemaVersion))" -ForegroundColor Cyan
Write-Host "Target Directory : $resolvedTarget" -ForegroundColor White
Write-Host "Detected Tools   : $(if ($detected.Count -gt 0) { ($detected | ForEach-Object { "$($_.id) [$($_.hookMode)]" }) -join ', ' } else { 'none (defaults to antigravity baseline)' })" -ForegroundColor Green
if (-not $DetectOnly) {
    Write-Host "Selected Tools   : $($selectedIds -join ', ')" -ForegroundColor Yellow
    foreach ($act in $actions) {
        Write-Host ("  [{0,-13}] {1} ({2} - {3})" -f $act.status, $act.file, $act.harness, $act.hookMode) -ForegroundColor White
    }
}
Write-Host "==========================================================" -ForegroundColor Cyan
exit 0
