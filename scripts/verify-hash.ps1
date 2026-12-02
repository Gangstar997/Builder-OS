# scripts/verify-hash.ps1
# Computes deterministic SHA-256 hash with LF line-ending normalization.
param(
    [Parameter(Mandatory=$true)][string]$FilePath
)

if (-not (Test-Path $FilePath)) {
    Write-Error "File not found: $FilePath"
    exit 1
}

# Read content as text and normalize CRLF to LF
$rawText = [System.IO.File]::ReadAllText($FilePath)
$normalizedText = $rawText.Replace("`r`n", "`n").Replace("`r", "`n")

# Compute SHA-256
$hasher = [System.Security.Cryptography.SHA256]::Create()
$bytes = [System.Text.Encoding]::UTF8.GetBytes($normalizedText)
$hashBytes = $hasher.ComputeHash($bytes)
$hash = -join ($hashBytes | ForEach-Object { "{0:x2}" -f $_ })

Write-Output $hash
