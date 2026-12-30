# The two signed files come from the SDK revision used by Patrick's GPU build.
# Keep them out of release installs, saves, shader caches and diagnostic ZIPs.
function Test-PatrickFsrBinary62([string]$Path, [long]$Bytes, [string]$ObjectId) {
    Assert-PlainPath $Path
    if (![IO.File]::Exists($Path) -or [IO.FileInfo]::new($Path).Length -ne $Bytes) { return $false }
    # Verify against the pinned Git blob before checking the Windows signature.
    $stream = [IO.File]::OpenRead($Path)
    $hash = [Security.Cryptography.SHA1]::Create()
    try {
        $header = [Text.Encoding]::ASCII.GetBytes("blob $Bytes`0")
        [void]$hash.TransformBlock($header,0,$header.Length,$header,0)
        $buffer = [byte[]]::new(1MB)
        while (($read=$stream.Read($buffer,0,$buffer.Length)) -gt 0) {
            [void]$hash.TransformBlock($buffer,0,$read,$buffer,0)
        }
        [void]$hash.TransformFinalBlock([byte[]]::new(0),0,0)
        if ([BitConverter]::ToString($hash.Hash).Replace('-','') -ne $ObjectId) { return $false }
    } finally { $stream.Dispose(); $hash.Dispose() }
    $sig=Get-AuthenticodeSignature -LiteralPath $Path
    return $sig.Status -eq 'Valid' -and $sig.SignerCertificate.Subject -match 'Advanced Micro Devices'
}
function Install-PatrickFsr62([string]$Folder) {
    $sdk='7539ae8b6568ad29ed78a753404351daf3b5cca7'
    $base="https://raw.githubusercontent.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK/$sdk/Kits/FidelityFX/signedbin"
    $pins=@(
        @{File='amd_fidelityfx_loader_dx12.dll';Size=39184;Id='f1afee09dd3bcded005c722b1e94befb3ee3f9e6'}
        @{File='amd_fidelityfx_upscaler_dx12.dll';Size=57664272;Id='6d01d9f52c412fc336350f04e948eb1bee196a38'}
    )
    Assert-PlainPath $Folder
    [void][IO.Directory]::CreateDirectory($Folder)
    $ProgressPreference='SilentlyContinue'
    foreach ($entry in $pins) {
        $dest=Join-Path $Folder $entry.File
        if (Test-PatrickFsrBinary62 $dest $entry.Size $entry.Id) { continue }
        $temp=Join-Path $Folder ("download-"+[guid]::NewGuid().ToString('N')+'.dll')
        try {
            Write-Host "Downloading $($entry.File) from AMD FidelityFX SDK v2.4.0"
            Invoke-WebRequest -UseBasicParsing -Uri "$base/$($entry.File)" -OutFile $temp -TimeoutSec 240 -ErrorAction Stop
            if (!(Test-PatrickFsrBinary62 $temp $entry.Size $entry.Id)) { throw 'File identity or AMD signature mismatch.' }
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
