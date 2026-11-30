# Export an existing PFX certificate as Base64 for GitHub Secrets

$ErrorActionPreference = "Stop"

$PfxPath = Join-Path $PSScriptRoot "AlexanderT.pfx"

try {
    if (-not (Test-Path $PfxPath)) {
        throw "PFX file not found: $PfxPath"
    }

    # Read the existing PFX file
    $PfxBytes = [IO.File]::ReadAllBytes($PfxPath)
    $Base64 = [Convert]::ToBase64String($PfxBytes)

    Write-Host ""
    Write-Host "GitHub Secret: CERT_PFX"
    Write-Host "Copy the value below:"
    Write-Host ""

    Write-Output $Base64    
    Write-Host ""
    Read-Host "Press Enter to exit"
}
catch {
    Write-Host "ERROR: $_" -ForegroundColor Red
    Write-Host ""
    Read-Host "Press Enter to exit"
    exit 1
}
