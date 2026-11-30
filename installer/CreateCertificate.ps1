
# Create a self-signed code signing certificate and export it for GitHub Actions

$ErrorActionPreference = "Stop"

$Subject = "CN=Alexander Tverskoy, E=astverskoy@gmail.com"
$Password = "1234"
$ValidityYears = 5

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$PfxPath = Join-Path $ScriptDir "AlexanderT.pfx"
$CerPath = Join-Path $ScriptDir "AlexanderT.cer"

try {
    Write-Host "Creating code signing certificate..." -ForegroundColor Cyan

    # Remove the previous certificate with the same subject
    Get-ChildItem Cert:\CurrentUser\My |
        Where-Object { $_.Subject -eq $Subject } |
        Remove-Item

    # Create a new self-signed certificate
    $Cert = New-SelfSignedCertificate `
        -Type CodeSigningCert `
        -Subject $Subject `
        -CertStoreLocation "Cert:\CurrentUser\My" `
        -NotAfter (Get-Date).AddYears($ValidityYears) `
        -KeyExportPolicy Exportable `
        -KeyAlgorithm RSA `
        -KeyLength 3072 `
        -HashAlgorithm SHA256

    if (-not $Cert.HasPrivateKey) {
        throw "Certificate does not contain a private key"
    }

    Write-Host "Installing certificate into trusted stores..." -ForegroundColor Cyan

    # Trust the certificate on this computer
    $RootStore = New-Object System.Security.Cryptography.X509Certificates.X509Store(
        "Root", "CurrentUser"
    )
    $RootStore.Open("ReadWrite")
    $RootStore.Add($Cert)
    $RootStore.Close()

    $PublisherStore = New-Object System.Security.Cryptography.X509Certificates.X509Store(
        "TrustedPublisher", "CurrentUser"
    )
    $PublisherStore.Open("ReadWrite")
    $PublisherStore.Add($Cert)
    $PublisherStore.Close()

    # Export the public certificate
    Export-Certificate -Cert $Cert -FilePath $CerPath -Force | Out-Null

    # Export the private certificate as PFX
    $SecurePassword = ConvertTo-SecureString $Password -AsPlainText -Force

    Export-PfxCertificate `
        -Cert $Cert `
        -FilePath $PfxPath `
        -Password $SecurePassword `
        -Force | Out-Null

    # Convert PFX to Base64 for GitHub Secrets
    $Base64 = [Convert]::ToBase64String(
        [IO.File]::ReadAllBytes($PfxPath)
    )

    Set-Clipboard -Value $Base64

    Write-Host ""
    Write-Host "Certificate created successfully!" -ForegroundColor Green
    Write-Host "PFX: $PfxPath"
    Write-Host "CER: $CerPath"
    Write-Host "Thumbprint: $($Cert.Thumbprint)"
    Write-Host "Valid until: $($Cert.NotAfter)"
    Write-Host ""
    Write-Host "Base64 copied to clipboard." -ForegroundColor Green
    Write-Host "GitHub Secret name: CERT_PFX"
    Write-Host ""
    Write-Host $Base64
    Write-Host ""
    Read-Host "Press Enter to exit"
}
catch {
    Write-Host "ERROR: $_" -ForegroundColor Red
    Write-Host ""
    Read-Host "Press Enter to exit"
    exit 1
}
