# The two signed files come from the SDK revision used by Patrick's GPU build.
# Keep them out of release installs, saves, shader caches and diagnostic ZIPs.
function Test-PatrickFsrBinary62([string]$Path, [long]$Bytes, [string]$Sha256) {
    Assert-PlainPath $Path
    if (![IO.File]::Exists($Path) -or [IO.FileInfo]::new($Path).Length -ne $Bytes) { return $false }
    # Verified for the pinned SDK files by the Windows Test 62 workflow.
    if ((Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -ne $Sha256) { return $false }
    $sig=Get-AuthenticodeSignature -LiteralPath $Path
    return $sig.Status -eq 'Valid' -and $sig.SignerCertificate.Subject -match 'Advanced Micro Devices'
}
function Install-PatrickFsr62([string]$Folder) {
    $sdk='7539ae8b6568ad29ed78a753404351daf3b5cca7'
    $base="https://raw.githubusercontent.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK/$sdk/Kits/FidelityFX/signedbin"
    $pins=@(
        @{File='amd_fidelityfx_loader_dx12.dll';Size=39184;Sha256='E2191D3C0828BE45EB8AFFD4E3EC0378F2293ADC345B772A7170EDCF3B021ECB'}
        @{File='amd_fidelityfx_upscaler_dx12.dll';Size=57664272;Sha256='AAD4FCCCCB29084A655F9A4F9F613BD22C8C03FB4A0F8840148CC6543B4CCACE'}
    )
    Assert-PlainPath $Folder
    [void][IO.Directory]::CreateDirectory($Folder)
    $ProgressPreference='SilentlyContinue'
    foreach ($entry in $pins) {
        $dest=Join-Path $Folder $entry.File
        if (Test-PatrickFsrBinary62 $dest $entry.Size $entry.Sha256) { continue }
        $temp=Join-Path $Folder ("download-"+[guid]::NewGuid().ToString('N')+'.dll')
        try {
            Write-Host "Downloading $($entry.File) from AMD FidelityFX SDK v2.4.0"
            Invoke-WebRequest -UseBasicParsing -Uri "$base/$($entry.File)" -OutFile $temp -TimeoutSec 240 -ErrorAction Stop
            if (!(Test-PatrickFsrBinary62 $temp $entry.Size $entry.Sha256)) { throw 'File identity or AMD signature mismatch.' }
            Assert-PlainPath $dest
            if ([IO.File]::Exists($dest)) { [IO.File]::Replace($temp,$dest,$null) }
            else { [IO.File]::Move($temp,$dest) }
        } catch {
            throw "FSR preparation failed for $($entry.File). $($_.Exception.Message) Use menu 6 or 7 for native 1080p."
        } finally {
            if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) }
        }
    }
    Write-Host 'Test 62 FidelityFX loader and upscaler verified. Frame generation off.'
}
