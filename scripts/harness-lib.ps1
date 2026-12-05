# scripts/harness-lib.ps1
# Shared data-plan loader, harness auto-detector, path guard, and hook event normalizer.

function Get-DefaultProtectedGovernancePaths {
    return @(
        "/.agents/",
        "/.claude/",
        "/.codex/",
        "/.openclaw/",
        "/.hermes/",
        "/scripts/",
        "/registers/",
        "/AGENTS.md",
        "/CLAUDE.md"
    )
}

function Get-DefaultExportExclusions {
    return @(
        "docs", "registers", "audit", ".agents", "AGENTS.md",
        "CLAUDE.md", ".claude", ".codex", ".openclaw", ".hermes"
    )
}

function Get-PowerShellExecutable {
    <#
    .SYNOPSIS
    Resolves pwsh (PowerShell 7+ on macOS/Linux/Windows) when available, falling back to powershell.exe on Windows.
    #>
    $pwsh = Get-Command "pwsh" -ErrorAction SilentlyContinue
    if ($pwsh) { return $pwsh.Source }
    $winPs = Get-Command "powershell.exe" -ErrorAction SilentlyContinue
    if ($winPs) { return $winPs.Source }
    $ps = Get-Command "powershell" -ErrorAction SilentlyContinue
    if ($ps) { return $ps.Source }
    return "pwsh"
}

function Get-HarnessPlan {
    <#
    .SYNOPSIS
    Loads .agents/harness-plan.json cleanly or returns $null if missing/corrupt.
    #>
    param([string]$WsRoot)
    if ([string]::IsNullOrWhiteSpace($WsRoot)) { return $null }
    $planPath = Join-Path $WsRoot ".agents/harness-plan.json"
    if (-not (Test-Path -LiteralPath $planPath)) { return $null }
    try {
        return (Get-Content -LiteralPath $planPath -Raw -Encoding UTF8 | ConvertFrom-Json)
    } catch {
        return $null
    }
}

function Get-HarnessExportExclusions {
    <#
    .SYNOPSIS
    Returns the union of export-excluded governance paths from harness-plan.json plus fail-safe defaults.
    #>
    param([string]$WsRoot)
    $items = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($d in (Get-DefaultExportExclusions)) { [void]$items.Add($d) }
    $plan = Get-HarnessPlan -WsRoot $WsRoot
    if ($plan -and $plan.exportExcludedPaths) {
        foreach ($p in $plan.exportExcludedPaths) {
            if (-not [string]::IsNullOrWhiteSpace("$p")) { [void]$items.Add("$p".Trim()) }
        }
    }
    return @($items)
}

function Test-ProtectedGovernancePath {
    <#
    .SYNOPSIS
    Returns $true if the normalized path is outside wsRoot or targets protected OS control-plane, hook, script, or register files.
    #>
    param(
        [string]$NormalizedPath,
        [string]$WsRoot,
        $Plan
    )
    if ([string]::IsNullOrWhiteSpace($NormalizedPath)) { return $true }

    $relPath = $NormalizedPath
    if (-not [string]::IsNullOrWhiteSpace($WsRoot)) {
        $normRoot = [System.IO.Path]::GetFullPath($WsRoot).Replace('\', '/').TrimEnd('/')
        if (-not ($NormalizedPath.Equals($normRoot, [System.StringComparison]::OrdinalIgnoreCase) -or
                 $NormalizedPath.StartsWith($normRoot + '/', [System.StringComparison]::OrdinalIgnoreCase))) {
            # Fail closed on writes outside the workspace root
            return $true
        }
        $relPath = $NormalizedPath.Substring($normRoot.Length)
    }

    $protected = [System.Collections.Generic.List[string]]::new()
    foreach ($d in (Get-DefaultProtectedGovernancePaths)) { $protected.Add($d) }
    if ($Plan -and $Plan.protectedGovernancePaths) {
        foreach ($p in $Plan.protectedGovernancePaths) {
            if (-not [string]::IsNullOrWhiteSpace("$p") -and ($protected -notcontains "$p")) {
                $protected.Add("$p")
            }
        }
    }

    foreach ($rulePath in $protected) {
        $escaped = [regex]::Escape($rulePath)
        # Match either at workspace root (/scripts/, /.agents/hooks.json) or project governance root (/projects/<name>/registers/, /projects/<name>/AGENTS.md)
        if ($rulePath.EndsWith('/')) {
            if ($relPath -match ("^" + $escaped) -or $relPath -match ("^/projects/[^/]+" + $escaped)) {
                return $true
            }
        } else {
            if ($relPath.Equals($rulePath, [System.StringComparison]::OrdinalIgnoreCase) -or
                $relPath -match ("^/projects/[^/]+" + $escaped + '$')) {
                return $true
            }
        }
    }
    return $false
}

function Resolve-HarnessToolKind {
    <#
    .SYNOPSIS
    Maps a native tool name via harness-plan.json into shell_exec, file_write, file_edit, read_only, or unknown.
    #>
    param(
        [string]$ToolName,
        [string]$HarnessId,
        $Plan
    )
    if ([string]::IsNullOrWhiteSpace($ToolName)) { return "unknown" }

    # Prefer the detected adapter's toolMap first, then scan all registered profiles deterministically.
    $candidates = [System.Collections.Generic.List[object]]::new()
    if ($Plan -and $Plan.harnesses) {
        if ($HarnessId -and ($Plan.harnesses.PSObject.Properties.Name -contains $HarnessId)) {
            $candidates.Add($Plan.harnesses.$HarnessId)
        }
        foreach ($prop in $Plan.harnesses.PSObject.Properties) {
            if ($prop.Name -ne $HarnessId) { $candidates.Add($prop.Value) }
        }
    }

    foreach ($prof in $candidates) {
        if (-not $prof.toolMap) { continue }
        foreach ($kind in @("shell_exec", "file_write", "file_edit", "read_only")) {
            $list = $prof.toolMap.$kind
            if ($list -and ($list -contains $ToolName)) { return $kind }
        }
    }

    # Minimal hardcoded baseline only for antigravity core tools if plan is absent.
    switch ($ToolName) {
        "run_command" { return "shell_exec" }
        "write_file"  { return "file_write" }
        "edit_file"   { return "file_edit" }
        "read_file"   { return "read_only" }
    }
    return "unknown"
}

function ConvertTo-CanonicalHookEvent {
    <#
    .SYNOPSIS
    Normalizes Antigravity, Claude Code, and canonical bridge JSON payloads into one event contract.
    #>
    param(
        [string]$RawInput,
        [string]$DefaultWsRoot,
        $Plan
    )
    $payload = $RawInput | ConvertFrom-Json

    # Determine workspace root
    $wsRoot = if ($payload.workspaceRoot) {
        "$($payload.workspaceRoot)"
    } elseif ($payload.workspacePaths -and $payload.workspacePaths.Count -gt 0) {
        "$($payload.workspacePaths[0])"
    } elseif ($payload.cwd) {
        "$($payload.cwd)"
    } else {
        $DefaultWsRoot
    }

    # Determine adapter format and raw tool fields
    $adapter = "antigravity"
    $toolName = ""
    $toolArgs = $null
    $sessionId = $payload.conversationId
    $stepId = $payload.stepIdx

    if ($payload.actionKind -and $payload.toolName) {
        $adapter = if ($payload.payloadAdapter) { "$($payload.payloadAdapter)" } else { "canonical" }
        $toolName = "$($payload.toolName)"
        $toolArgs = $payload.toolArgs
        if ($payload.sessionId) { $sessionId = $payload.sessionId }
    } elseif ($payload.hook_event_name -or ($payload.tool_name -and -not $payload.toolCall)) {
        $adapter = "claude-code"
        $toolName = "$($payload.tool_name)"
        $toolArgs = $payload.tool_input
        if ($payload.session_id) { $sessionId = $payload.session_id }
    } elseif ($payload.toolCall) {
        $adapter = "antigravity"
        $toolName = "$($payload.toolCall.name)"
        $toolArgs = $payload.toolCall.args
    }

    $harnessId = if ($payload.harnessId) {
        "$($payload.harnessId)"
    } elseif ($adapter -eq "claude-code") {
        "claude-code"
    } else {
        "antigravity"
    }

    $actionKind = if ($payload.actionKind) {
        "$($payload.actionKind)"
    } else {
        Resolve-HarnessToolKind -ToolName $toolName -HarnessId $harnessId -Plan $Plan
    }

    $cmdLine = ""
    $targetPaths = [System.Collections.Generic.List[string]]::new()
    if ($toolArgs) {
        if ($toolArgs.CommandLine) { $cmdLine = "$($toolArgs.CommandLine)" }
        elseif ($toolArgs.commandLine) { $cmdLine = "$($toolArgs.commandLine)" }
        elseif ($toolArgs.command) { $cmdLine = "$($toolArgs.command)" }
        elseif ($toolArgs.cmd) { $cmdLine = "$($toolArgs.cmd)" }

        foreach ($propName in @("Path", "path", "file_path", "target_file", "notebook_path", "TargetFile")) {
            $val = $toolArgs.$propName
            if ($val -and -not [string]::IsNullOrWhiteSpace("$val")) {
                $targetPaths.Add("$val")
                break
            }
        }
        if ($toolArgs.edits -and ($toolArgs.edits -is [System.Collections.IEnumerable])) {
            foreach ($ed in $toolArgs.edits) {
                $edPath = if ($ed.file_path) { $ed.file_path } elseif ($ed.path) { $ed.path } else { $null }
                if ($edPath -and ($targetPaths -notcontains "$edPath")) { $targetPaths.Add("$edPath") }
            }
        }
    }
    if ($payload.commandLine -and [string]::IsNullOrWhiteSpace($cmdLine)) { $cmdLine = "$($payload.commandLine)" }
    if ($payload.targetPaths) {
        foreach ($tp in $payload.targetPaths) {
            if (-not [string]::IsNullOrWhiteSpace("$tp") -and ($targetPaths -notcontains "$tp")) { $targetPaths.Add("$tp") }
        }
    }

    return [PSCustomObject]@{
        wsRoot      = $wsRoot
        adapter     = $adapter
        harnessId   = $harnessId
        toolName    = $toolName
        actionKind  = $actionKind
        commandLine = $cmdLine
        targetPaths = @($targetPaths)
        toolArgs    = $toolArgs
        sessionId   = $sessionId
        stepId      = $stepId
        error       = $payload.error
        cwd         = $payload.cwd
        rawPayload  = $payload
    }
}

function Format-HookDecisionResponse {
    <#
    .SYNOPSIS
    Translates canonical verdicts (allow|ask|force_ask|deny) to the calling harness response format without ever downgrading force_ask to allow.
    #>
    param(
        [string]$Verdict,
        [string]$Reason,
        [string]$Adapter,
        $Plan
    )
    $mapped = $Verdict
    if ($Plan -and $Plan.harnesses -and ($Plan.harnesses.PSObject.Properties.Name -contains $Adapter)) {
        $dMap = $Plan.harnesses.$Adapter.decisionMap
        if ($dMap -and $dMap.$Verdict) { $mapped = "$($dMap.$Verdict)" }
    } elseif ($Adapter -eq "claude-code" -and $Verdict -eq "force_ask") {
        $mapped = "ask"
    }

    if ($Adapter -eq "claude-code") {
        return ([PSCustomObject]@{
            hookSpecificOutput = [PSCustomObject]@{
                hookEventName            = "PreToolUse"
                permissionDecision       = $mapped
                permissionDecisionReason = $Reason
            }
        } | ConvertTo-Json -Depth 4 -Compress)
    }

    return ([PSCustomObject]@{
        decision = $mapped
        reason   = $Reason
    } | ConvertTo-Json -Compress)
}

function Get-DetectedHarnesses {
    <#
    .SYNOPSIS
    Detects active or installed AI coding harnesses deterministically from harness-plan.json indicators.
    #>
    param(
        [string]$WsRoot,
        $Plan,
        [switch]$SkipCliLookup
    )
    $found = [System.Collections.Generic.List[PSCustomObject]]::new()
    if (-not $Plan -or -not $Plan.harnesses) { return @() }

    $order = if ($Plan.priorityOrder) { @($Plan.priorityOrder) } else { @($Plan.harnesses.PSObject.Properties.Name) }
    foreach ($id in $order) {
        if ($id -eq "custom" -or -not ($Plan.harnesses.PSObject.Properties.Name -contains $id)) { continue }
        $prof = $Plan.harnesses.$id
        $signals = [System.Collections.Generic.List[string]]::new()

        if ($prof.detect.envVars) {
            foreach ($ev in $prof.detect.envVars) {
                $val = [Environment]::GetEnvironmentVariable("$ev")
                if (-not [string]::IsNullOrWhiteSpace($val)) { $signals.Add("env:$ev") }
            }
        }
        if ($prof.detect.workspaceMarkers) {
            foreach ($mk in $prof.detect.workspaceMarkers) {
                $mkPath = Join-Path $WsRoot "$mk"
                if (Test-Path -LiteralPath $mkPath) { $signals.Add("marker:$mk") }
            }
        }
        if (-not $SkipCliLookup -and $prof.detect.cliCommands) {
            foreach ($cmd in $prof.detect.cliCommands) {
                if (Get-Command "$cmd" -ErrorAction SilentlyContinue) { $signals.Add("cli:$cmd") }
            }
        }

        if ($signals.Count -gt 0) {
            $found.Add([PSCustomObject]@{
                id          = $id
                displayName = $prof.displayName
                hookMode    = $prof.hookMode
                signals     = @($signals)
            })
        }
    }
    return @($found)
}
