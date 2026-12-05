# scripts/verify-approval.ps1
# Canonical PreToolUse / Bridge Hook: enforces token-bound src/ writes, Gate 4 destructive command guards,
# protected control-plane boundaries, and fail-closed verification across mapped AI harnesses.
param()

$rawInput = [Console]::In.ReadToEnd()
$baseWsRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot "harness-lib.ps1")

function Write-HookVerdict {
    param([string]$Verdict, [string]$Reason, [string]$Adapter, $Plan)
    [Console]::Out.WriteLine((Format-HookDecisionResponse -Verdict $Verdict -Reason $Reason -Adapter $Adapter -Plan $Plan))
    exit 0
}

# Fail-closed default
$adapter = "antigravity"
$activePlan = $null

try {
    if ([string]::IsNullOrWhiteSpace($rawInput)) {
        Write-HookVerdict -Verdict "ask" -Reason "SECURITY GUARD: Empty hook payload received; failing closed to Project Owner." -Adapter $adapter -Plan $activePlan
    }

    $basePlanFile = Join-Path $baseWsRoot ".agents/harness-plan.json"
    $activePlan = Get-HarnessPlan -WsRoot $baseWsRoot
    if ((Test-Path -LiteralPath $basePlanFile) -and -not $activePlan) {
        Write-HookVerdict -Verdict "ask" -Reason "SECURITY GUARD: Corrupted .agents/harness-plan.json; failing closed to Project Owner." -Adapter $adapter -Plan $null
    }

    $event = ConvertTo-CanonicalHookEvent -RawInput $rawInput -DefaultWsRoot $baseWsRoot -Plan $activePlan
    $adapter = $event.adapter

    # Prefer event workspace plan only when it differs from baseWsRoot; fail closed if corrupt
    $normBaseRoot = [System.IO.Path]::GetFullPath($baseWsRoot).Replace('\', '/').TrimEnd('/')
    $normEventRoot = [System.IO.Path]::GetFullPath($event.wsRoot).Replace('\', '/').TrimEnd('/')
    $isWinHost = ($PSVersionTable.PSEdition -eq 'Desktop') -or $IsWindows -or ($env:OS -eq 'Windows_NT')
    $rootCmp = if ($isWinHost) { [System.StringComparison]::OrdinalIgnoreCase } else { [System.StringComparison]::Ordinal }

    if (-not $normEventRoot.Equals($normBaseRoot, $rootCmp)) {
        $eventPlanFile = Join-Path $event.wsRoot ".agents/harness-plan.json"
        if (Test-Path -LiteralPath $eventPlanFile) {
            $eventPlan = Get-HarnessPlan -WsRoot $event.wsRoot
            if (-not $eventPlan) {
                Write-HookVerdict -Verdict "ask" -Reason "SECURITY GUARD: Corrupted workspace harness-plan.json; failing closed to Project Owner." -Adapter $adapter -Plan $activePlan
            }
            $activePlan = $eventPlan
        }
    }

    # 1. Read-only tools pass through cleanly
    if ($event.actionKind -eq "read_only") {
        Write-HookVerdict -Verdict "allow" -Reason "Read-only inspection permitted" -Adapter $adapter -Plan $activePlan
    }

    # 2. Fail closed on unmapped or unknown tools
    if ($event.actionKind -eq "unknown") {
        Write-HookVerdict -Verdict "ask" -Reason "SECURITY GUARD: Unmapped or unknown tool '$($event.toolName)' is not declared in harness-plan.json. Failing closed to Project Owner." -Adapter $adapter -Plan $activePlan
    }

    # 3. Shell execution (Gate 4: Destructive / External Commands)
    if ($event.actionKind -eq "shell_exec") {
        $cmd = $event.commandLine
        if ([string]::IsNullOrWhiteSpace($cmd)) {
            Write-HookVerdict -Verdict "ask" -Reason "SECURITY GUARD: Empty shell command payload; failing closed to Project Owner." -Adapter $adapter -Plan $activePlan
        }

        $destructivePatterns = @(
            'git\s+push',
            'npm\s+publish',
            'rmdir\s+/s',
            'Remove-Item.*-Recurse.*-Force',
            'rm\s+-[a-zA-Z]*r[a-zA-Z]*f',
            'rm\s+--no-preserve-root',
            'mkfs\.',
            'dd\s+if=.*of=/dev/',
            'chmod\s+-R\s+777\s+/',
            'drop\s+database',
            'drop\s+table',
            'format\s+[a-zA-Z]:',
            'net\s+user'
        )

        foreach ($pattern in $destructivePatterns) {
            if ($cmd -match $pattern) {
                Write-HookVerdict -Verdict "force_ask" -Reason "SECURITY GATE 4: Destructive or external action detected ('$cmd'). Explicit Project Owner authorization required." -Adapter $adapter -Plan $activePlan
            }
        }

        Write-HookVerdict -Verdict "allow" -Reason "Command evaluated as safe" -Adapter $adapter -Plan $activePlan
    }

    # 4. File mutation tools (file_write / file_edit; handles single and MultiEdit multi-path payloads)
    if ($event.actionKind -in @("file_write", "file_edit")) {
        if (-not $event.targetPaths -or $event.targetPaths.Count -eq 0) {
            Write-HookVerdict -Verdict "ask" -Reason "SECURITY GUARD: Missing target file path on '$($event.toolName)'; failing closed to Project Owner." -Adapter $adapter -Plan $activePlan
        }

        $verifyHashScript = Join-Path $PSScriptRoot "verify-hash.ps1"
        $matchedApprovalId = $null
        $summaryReason = "File modification permitted within workspace rules"
        $registerCache = @{}
        $specHashCache = @{}
        $nowUtc = (Get-Date).ToUniversalTime()
        $fileCmp = $rootCmp

        foreach ($targetPath in $event.targetPaths) {
            $resolvedPath = if ([System.IO.Path]::IsPathRooted($targetPath)) {
                $targetPath
            } else {
                Join-Path $event.wsRoot $targetPath
            }
            $normalizedPath = [System.IO.Path]::GetFullPath($resolvedPath).Replace('\', '/')

            # Guard A: Protect OS control-plane, hook configs, harness plan, scripts, registers, and outside-workspace paths
            if (Test-ProtectedGovernancePath -NormalizedPath $normalizedPath -WsRoot $event.wsRoot -Plan $activePlan) {
                Write-HookVerdict -Verdict "ask" -Reason "SECURITY GUARD: Modification to protected governance/control-plane or external path '$normalizedPath' requires explicit Project Owner authorization." -Adapter $adapter -Plan $activePlan
            }

            # Guard B: Docs drafting & templates allowed
            if ($normalizedPath -match '/docs/drafts/' -or
                $normalizedPath -match '/docs/.*\.md$' -or
                $normalizedPath -match '/templates/') {
                $summaryReason = "Documentation drafting or template authoring permitted"
                continue
            }

            # Guard C: Implementation in src/ -> Strictly gated by token + LF-normalized spec SHA-256
            if ($normalizedPath -match '/src/') {
                if ($normalizedPath -match '/projects/([^/]+)/') {
                    $projectName = $Matches[1]
                    $projectDir = Join-Path (Join-Path $event.wsRoot "projects") $projectName
                    $registerFile = Join-Path (Join-Path $projectDir "registers") "approval-register.json"

                    if (-not $registerCache.ContainsKey($registerFile)) {
                        if (-not (Test-Path -LiteralPath $registerFile)) {
                            Write-HookVerdict -Verdict "ask" -Reason "No approval register found for project '$projectName'. Modification to src/ requires an approved task token." -Adapter $adapter -Plan $activePlan
                        }

                        $parsedTokens = @()
                        try {
                            $parsedTokens = Get-Content -Path $registerFile -Raw | ConvertFrom-Json
                            if (-not ($parsedTokens -is [System.Collections.IEnumerable])) { $parsedTokens = @($parsedTokens) }
                        } catch {
                            $parsedTokens = @()
                        }
                        $registerCache[$registerFile] = $parsedTokens
                    }
                    $tokens = $registerCache[$registerFile]

                    $matchedToken = $null
                    foreach ($tok in $tokens) {
                        if ($tok.status -eq "ACTIVE") {
                            $expires = [DateTime]::Parse($tok.expiresAtUtc).ToUniversalTime()
                            if ($nowUtc -le $expires) {
                                foreach ($file in $tok.allowedFiles) {
                                    $cleanFile = $file.Replace('\', '/')
                                    if ($normalizedPath.EndsWith($cleanFile, $fileCmp) -or $normalizedPath -match [regex]::Escape($cleanFile)) {
                                        $matchedToken = $tok
                                        break
                                    }
                                }
                            }
                        }
                        if ($matchedToken) { break }
                    }

                    if (-not $matchedToken) {
                        Write-HookVerdict -Verdict "ask" -Reason "File modification in '$normalizedPath' does not have an active PO approval token. Requesting Project Owner approval." -Adapter $adapter -Plan $activePlan
                    }

                    $specPath = $matchedToken.specPath
                    $cleanSpecPath = "$specPath".Replace('\', '/')
                    $fullSpecPath = if ([System.IO.Path]::IsPathRooted($cleanSpecPath)) { $cleanSpecPath } else { Join-Path $projectDir $cleanSpecPath }
                    if (-not $specHashCache.ContainsKey($fullSpecPath)) {
                        $specHashCache[$fullSpecPath] = (& $verifyHashScript -FilePath $fullSpecPath)
                    }
                    $currentHash = $specHashCache[$fullSpecPath]

                    if ($currentHash -ne $matchedToken.documentSha256) {
                        Write-HookVerdict -Verdict "deny" -Reason "SECURITY LOCK (Gate 3): Approved specification '$specPath' has been altered (Hash mismatch). All active task approvals are revoked until reviewed by the Project Owner." -Adapter $adapter -Plan $activePlan
                    }

                    $matchedApprovalId = $matchedToken.approvalId
                    $summaryReason = "Authorized by active approval token '$matchedApprovalId' with verified specification hash"
                    continue
                } else {
                    # Any src/ write outside /projects/<name>/ still requires explicit PO permission
                    Write-HookVerdict -Verdict "ask" -Reason "Modification to '$normalizedPath' in src/ outside an isolated project token requires Project Owner authorization." -Adapter $adapter -Plan $activePlan
                }
            }

            # Guard D: Unit tests in tests/ allowed inside workspace
            if ($normalizedPath -match '/tests/') {
                $summaryReason = "Test development permitted"
                continue
            }
        }

        Write-HookVerdict -Verdict "allow" -Reason $summaryReason -Adapter $adapter -Plan $activePlan
    }

    # Fail-closed fallback for any unexpected actionKind
    Write-HookVerdict -Verdict "ask" -Reason "SECURITY GUARD: Unhandled action kind '$($event.actionKind)'; failing closed to Project Owner." -Adapter $adapter -Plan $activePlan

} catch {
    Write-HookVerdict -Verdict "ask" -Reason "Verification hook encountered an evaluation notice: $($_.Exception.Message). Failing closed to Project Owner." -Adapter $adapter -Plan $activePlan
}
