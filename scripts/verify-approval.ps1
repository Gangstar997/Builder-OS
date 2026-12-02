# scripts/verify-approval.ps1
# PreToolUse Hook: Enforces cryptographic document-bound approvals and least-privilege scoping.
param()

$rawInput = [Console]::In.ReadToEnd()

# Default fallback response
$response = @{
    decision = "allow"
    reason   = "Default allow"
}

try {
    if ([string]::IsNullOrWhiteSpace($rawInput)) {
        [Console]::Out.WriteLine(($response | ConvertTo-Json -Compress))
        exit 0
    }

    $payload = $rawInput | ConvertFrom-Json

    # 1. Dynamically resolve workspace root
    $wsRoot = if ($payload.workspacePaths -and $payload.workspacePaths.Count -gt 0) {
        $payload.workspacePaths[0]
    } elseif ($payload.cwd) {
        $payload.cwd
    } else {
        Split-Path -Parent $PSScriptRoot
    }

    $toolName = $payload.toolCall.name
    $toolArgs = $payload.toolCall.args

    # 2. Handle run_command inspection (Gate 4: Destructive / External Commands)
    if ($toolName -eq "run_command") {
        $cmd = if ($toolArgs.CommandLine) { $toolArgs.CommandLine } else { $toolArgs.commandLine }
        
        $destructivePatterns = @(
            'git\s+push',
            'npm\s+publish',
            'rmdir\s+/s',
            'Remove-Item.*-Recurse.*-Force',
            'drop\s+database',
            'drop\s+table',
            'format\s+[a-zA-Z]:',
            'net\s+user'
        )

        foreach ($pattern in $destructivePatterns) {
            if ($cmd -match $pattern) {
                $response = @{
                    decision = "force_ask"
                    reason   = "SECURITY GATE 4: Destructive or external action detected ('$cmd'). Explicit Project Owner authorization required."
                }
                [Console]::Out.WriteLine(($response | ConvertTo-Json -Compress))
                exit 0
            }
        }

        # Safe read / test commands pass through
        $response = @{
            decision = "allow"
            reason   = "Command evaluated as safe"
        }
        [Console]::Out.WriteLine(($response | ConvertTo-Json -Compress))
        exit 0
    }

    # 3. Handle File Operations (write_file / edit_file)
    if ($toolName -in @("write_file", "edit_file")) {
        $targetPath = if ($toolArgs.Path) { $toolArgs.Path } else { $toolArgs.path }
        
        # Resolve to full path and normalize to forward slashes
        $resolvedPath = if ([System.IO.Path]::IsPathRooted($targetPath)) {
            $targetPath
        } else {
            Join-Path $wsRoot $targetPath
        }
        $normalizedPath = [System.IO.Path]::GetFullPath($resolvedPath).Replace('\', '/')

        # Case A: Drafting in docs/drafts, adr, templates, or base .agents -> ALLOW
        if ($normalizedPath -match '/docs/drafts/' -or 
            $normalizedPath -match '/docs/.*\.md$' -or 
            $normalizedPath -match '/templates/' -or 
            $normalizedPath -match '/\.agents/') {
            $response = @{
                decision = "allow"
                reason   = "Documentation drafting or organization configuration permitted"
            }
            [Console]::Out.WriteLine(($response | ConvertTo-Json -Compress))
            exit 0
        }

        # Case B: Implementation in src/ -> GATED BY DOCUMENT-BOUND APPROVAL
        if ($normalizedPath -match '/src/') {
            # Extract project directory (e.g., .../projects/<project-name>/...)
            if ($normalizedPath -match '/projects/([^/]+)/') {
                $projectName = $Matches[1]
                $projectDir = Join-Path (Join-Path $wsRoot "projects") $projectName
                $registerFile = Join-Path (Join-Path $projectDir "registers") "approval-register.json"

                if (-not (Test-Path $registerFile)) {
                    $response = @{
                        decision = "ask"
                        reason   = "No approval register found for project '$projectName'. Modification to src/ requires an approved task token."
                    }
                    [Console]::Out.WriteLine(($response | ConvertTo-Json -Compress))
                    exit 0
                }

                $tokens = @()
                try {
                    $tokens = Get-Content -Path $registerFile -Raw | ConvertFrom-Json
                    if (-not ($tokens -is [System.Collections.IEnumerable])) {
                        $tokens = @($tokens)
                    }
                } catch {
                    $tokens = @()
                }

                # Find active token covering this file
                $matchedToken = $null
                $nowUtc = (Get-Date).ToUniversalTime()

                foreach ($tok in $tokens) {
                    if ($tok.status -eq "ACTIVE") {
                        $expires = [DateTime]::Parse($tok.expiresAtUtc).ToUniversalTime()
                        if ($nowUtc -le $expires) {
                            foreach ($file in $tok.allowedFiles) {
                                $cleanFile = $file.Replace('\', '/')
                                if ($normalizedPath.EndsWith($cleanFile) -or $normalizedPath -match [regex]::Escape($cleanFile)) {
                                    $matchedToken = $tok
                                    break
                                }
                            }
                        }
                    }
                    if ($matchedToken) { break }
                }

                if (-not $matchedToken) {
                    $response = @{
                        decision = "ask"
                        reason   = "File modification in '$normalizedPath' does not have an active PO approval token. Requesting Project Owner approval."
                    }
                    [Console]::Out.WriteLine(($response | ConvertTo-Json -Compress))
                    exit 0
                }

                # Verify Document Hash
                $specPath = $matchedToken.specPath
                $fullSpecPath = if ([System.IO.Path]::IsPathRooted($specPath)) { $specPath } else { Join-Path $projectDir $specPath }
                
                $verifyHashScript = Join-Path $PSScriptRoot "verify-hash.ps1"
                $currentHash = & $verifyHashScript -FilePath $fullSpecPath

                if ($currentHash -ne $matchedToken.documentSha256) {
                    $response = @{
                        decision = "deny"
                        reason   = "SECURITY LOCK (Gate 3): Approved specification '$specPath' has been altered (Hash mismatch). All active task approvals are revoked until reviewed by the Project Owner."
                    }
                    [Console]::Out.WriteLine(($response | ConvertTo-Json -Compress))
                    exit 0
                }

                # Valid token and valid spec hash -> AUTONOMOUS APPROVAL
                $response = @{
                    decision = "allow"
                    reason   = "Authorized by active approval token '$($matchedToken.approvalId)' with verified specification hash"
                }
                [Console]::Out.WriteLine(($response | ConvertTo-Json -Compress))
                exit 0
            }
        }

        # Case C: Unit tests in tests/ -> ALLOW if within workspace
        if ($normalizedPath -match '/tests/') {
            $response = @{
                decision = "allow"
                reason   = "Test development permitted"
            }
            [Console]::Out.WriteLine(($response | ConvertTo-Json -Compress))
            exit 0
        }
    }

} catch {
    # Fail safe: in case of error, ask user
    $response = @{
        decision = "ask"
        reason   = "Verification hook encountered an evaluation notice: $($_.Exception.Message). Prompting Project Owner."
    }
}

[Console]::Out.WriteLine(($response | ConvertTo-Json -Compress))
exit 0
