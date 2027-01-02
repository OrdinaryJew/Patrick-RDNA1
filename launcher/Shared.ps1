# Cache scope survives test number and Patrick rebuilds. Navi owns adapter,
# driver, PIX, shader and pipeline validity. Never import the old runtime's data.
. "$PSScriptRoot\Storage.ps1"
function Write-PatrickState([string]$Path,$Value) {
    Assert-PlainPath $Path
    $tmp = "$Path.$([guid]::NewGuid().ToString('N')).part"
    try {
        [IO.File]::WriteAllText($tmp,($Value | ConvertTo-Json -Depth 6 -Compress))
        if ([IO.File]::Exists($Path)) {
            [IO.File]::Replace($tmp,$Path,[System.Management.Automation.Language.NullString]::Value)
        } else { [IO.File]::Move($tmp,$Path) }
    } finally { [IO.File]::Delete($tmp) }
}

function Test-PatrickCacheIdentity([string]$Path,[string]$Key) {
    Assert-PlainPath $Path
    if (![IO.File]::Exists($Path) -or [IO.FileInfo]::new($Path).Length -gt 1024) { return $false }
    try { $meta = [IO.File]::ReadAllText($Path) | ConvertFrom-Json -ErrorAction Stop }
    catch { return $false }
    return ($meta.Scope -is [string] -and $meta.Scope -ceq $Key -and
        ($meta.Schema -is [int] -or $meta.Schema -is [long]) -and $meta.Schema -eq 1)
}

# The destination lease is held throughout. Move only Navi data, never the old
# installation, preload receipts, reports or save files. Never merge two trees.
function Move-PatrickPreviousCache([string]$Parent,[string]$Relative,[string]$Key) {
    if ([IO.Path]::GetFileName($Parent) -cne '1.0.3') { return }
    $target = "$Parent\$Relative\Runtime"
    Assert-PlainPath $target
    if (Test-Path -LiteralPath $target) { return }
    $local = [IO.Directory]::GetParent($Parent).FullName
    $old = "$local\Patrick\Prerelease-1.0.3\$Relative"
    $source = "$old\Runtime"
    if (![IO.Directory]::Exists($source)) { return }
    Assert-PlainPath $source
    Assert-PlainPath "$old\session.lock"
    if (![IO.File]::Exists("$old\session.lock")) { return }
    try { $previousLease = [IO.File]::Open("$old\session.lock",'Open','Read','None') }
    catch { throw 'Close the previous Patrick session and retry. Its Patrick cache could not be locked.' }
    try {
        if (!(Test-PatrickCacheIdentity "$old\identity.json" $Key)) {
            Write-Warning 'Previous Patrick cache identity does not match. Leaving it untouched.'
            return
        }
        Initialize-PatrickInventory
        [PatrickNaviInventory]::CheckTree([IO.DirectoryInfo]::new($source))
        # Directory.Move fails on cross-volume moves and existing destinations.
        [IO.Directory]::Move($source,$target)
    } finally { $previousLease.Dispose() }
}

function Open-PatrickSharedCache([string]$Root,$Navi,[ValidateSet('rdna1','stock_s','stock_x')][string]$Preset='rdna1') {
    if ($Navi.commit -cnotmatch '^[a-f0-9]{40}$' -or $Navi.sha256 -cnotmatch '^[a-f0-9]{64}$') {
        throw 'Invalid upstream cache identity.'
    }
    $parent = [IO.Directory]::GetParent([IO.Path]::GetFullPath($Root)).FullName
    # Retain the Test 1 namespace for the same preset. Never mix a stock
    # console's game settings, runtime, PSOs or discovery histories with it.
    $Preset = $Preset.ToLowerInvariant()
    $namespace = @{rdna1='v1';stock_s='v1-s';stock_x='v1-x'}[$Preset]
    $consoleName = if ($Preset -eq 'stock_x') { 'series-x' } else { 'series-s' }
    $relative = "SharedCache\Patrick\$($Navi.commit.Substring(0,12))\$namespace"
    $base = New-PatrickFolder "$parent\$relative"
    $path = "$base\identity.json"
    $key = "7952987A/$consoleName/$Preset/$($Navi.commit)/$($Navi.sha256)/v1"
    Assert-PlainPath "$base\session.lock"
    try { $lease = [IO.File]::Open("$base\session.lock",'OpenOrCreate','ReadWrite','None') }
    catch { throw 'Another Patrick session is using the Patrick shared cache, or its lock is unavailable.' }
    try {
        Assert-PlainPath $path
        if (![IO.File]::Exists($path)) {
            if (Get-ChildItem -LiteralPath $base -Force | Where-Object Name -ne 'session.lock') {
                throw "Unrecognized cache without identity at $base. No entries were imported."
            }
            Write-PatrickState $path ([ordered]@{Scope=$key; Schema=1})
        }
        if (!(Test-PatrickCacheIdentity $path $key)) { throw 'Incompatible Patrick cache. Existing data preserved.' }
        $static = New-PatrickFolder "$base\Static"
        $install = New-PatrickFolder "$base\Install"
        Move-PatrickPreviousCache $parent $relative $key
        $cache = New-PatrickFolder "$base\Runtime"
        foreach ($child in 'shaders','pipelines','pipelines\created-shaders.bin','pipelines\created-pipelines.bin',
            'dstorage_zlib','dstorage_zlib\data.bin','dstorage_zlib\index.bin') {
            Assert-PlainPath "$cache\$child"
        }
        [pscustomobject]@{
            Base=$base; Runtime=$cache; Static=$static; Lease=$lease; Preset=$Preset; Console=$consoleName
            Install=$install
        }
    } catch { $lease.Dispose(); throw }
}

function Get-PatrickWarmReceipt($Shared,$Build,[ValidateSet('Native','Quality')][string]$Scale) {
    $path = "$($Shared.Base)\preload-$Scale.json"
    Assert-PlainPath $path
    if (![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 16KB) { return }
    $value = [IO.File]::ReadAllText($path) | ConvertFrom-Json
    if ($value.Commit -ceq $Build.commit -and $value.Scale -ceq $Scale -and $value.Navi -ceq $Build.navi -and
        $value.Preset -ceq $Shared.Preset -and
        $value.Result.Status -cin 'Running','Observed','Unconfirmed','Incomplete','Failed') { return $value }
}

function Save-PatrickWarmReceipt($Shared,$Build,[ValidateSet('Native','Quality')][string]$Scale,$Result,[string]$Fingerprint) {
    $receipt = [ordered]@{
        Commit=$Build.commit; Navi=$Build.navi; Scale=$Scale; Preset=$Shared.Preset
        Utc=[datetime]::UtcNow.ToString('o'); Fingerprint=$Fingerprint
        Result=$Result; Scope='Last preload attempt on this build and scale. A drive must confirm actual reuse.'
    }
    Write-PatrickState "$($Shared.Base)\preload-$Scale.json" $receipt
}

function Show-PatrickSharedCache($Shared,$Build,[string]$Scale) {
    try {
        $receipt = Get-PatrickWarmReceipt $Shared $Build $Scale
        $last = if ($receipt) { $receipt.Result.Status } else { 'No record' }
        if ($last -eq 'Running') { $last = 'Interrupted' }
        $cache = $Shared.Runtime
        $catalogs = @(foreach ($file in 'created-pipelines.bin','created-shaders.bin') {
            $info = [IO.FileInfo]::new("$cache\pipelines\$file")
            if ($info.Exists) { $info.Length }
        })
        $state = if ($catalogs.Count -eq 2 -and ($catalogs | Measure-Object -Minimum).Minimum -ge 13) {
            'Catalogues present'
        } else { 'New or incomplete' }
        Write-Host "  Patrick shared cache    $state    Last preload    $last"
    } catch { Write-Warning 'Cache status unavailable.' }
}

# A fresh PSO run can contain tens of thousands of blobs. Enumerate their
# metadata in one pass, without opening gigabytes of driver data. The native
# runtime still checks the identity, digest and usability of each payload.
function Initialize-PatrickInventory {
    if ('PatrickNaviInventory' -as [type]) { return }
    Add-Type -TypeDefinition @'
using System;
using System.IO;
using System.Collections.Generic;
using System.Text;

public static class PatrickNaviInventory {
    static bool IsKey(string name, int length) {
        if (name.Length != length) return false;
        foreach (char c in name)
            if (!((c >= 'a' && c <= 'f') || (c >= '0' && c <= '9'))) return false;
        return true;
    }

    static void Check(FileSystemInfo item) {
        if ((item.Attributes & FileAttributes.ReparsePoint) != 0)
            throw new IOException("Redirected cache entry.");
    }

    public static void CheckTree(DirectoryInfo root) {
        Check(root);
        foreach (var child in root.EnumerateFileSystemInfos()) {
            Check(child);
            if (child is DirectoryInfo) CheckTree((DirectoryInfo)child);
        }
    }

    static SortedDictionary<string, FileInfo> Collect(string path, int digits, int header) {
        var entries = new SortedDictionary<string, FileInfo>(StringComparer.Ordinal);
        var root = new DirectoryInfo(path);
        Check(root);
        foreach (var sub in root.EnumerateDirectories()) {
            if (!IsKey(sub.Name, 2)) continue;
            Check(sub);
            foreach (var file in sub.EnumerateFiles()) {
                if (!IsKey(file.Name, digits - 2)) continue;
                Check(file);
                if (file.Length <= header) throw new InvalidDataException("Short Patrick cache entry.");
                entries.Add(sub.Name + file.Name, file);
            }
        }
        if (entries.Count == 0) throw new InvalidDataException("Patrick cache is empty.");
        return entries;
    }

    // v2 header = magic + 32-byte identity. Each record is a title key,
    // blob name and replacement digest, 16 bytes each. Many title keys
    // may use the same host blob. Run-local samplers have no manifest entry.
    public static string Inspect(string pipelineDir, string shaderDir, string manifest) {
        var blobs = Collect(pipelineDir, 32, 32);
        var shaders = Collect(shaderDir, 64, 4);
        using (var reader = new BinaryReader(File.OpenRead(manifest))) {
            var stream = reader.BaseStream;
            if (stream.Length <= 40 || (stream.Length - 40) % 48 != 0 ||
                Encoding.ASCII.GetString(reader.ReadBytes(8)) != "VICMAN02")
                throw new InvalidDataException("Incomplete Patrick manifest.");
            stream.Position = 40;
            while (stream.Position < stream.Length) {
                byte[] entry = reader.ReadBytes(48);
                string key = BitConverter.ToString(entry, 16, 16).Replace("-", "").ToLowerInvariant();
                if (!blobs.ContainsKey(key)) throw new InvalidDataException("Missing Patrick pipeline.");
            }
        }
        using (var data = new MemoryStream())
        using (var writer = new BinaryWriter(data))
        using (var hash = System.Security.Cryptography.SHA256.Create()) {
            foreach (var entries in new[] {blobs, shaders}) {
                writer.Write(entries.Count);
                foreach (var item in entries) {
                    writer.Write(item.Key);
                    writer.Write(item.Value.Length);
                    writer.Write(item.Value.LastWriteTimeUtc.Ticks);
                }
            }
            writer.Flush();
            data.Position = 0;
            return BitConverter.ToString(hash.ComputeHash(data)).Replace("-", "");
        }
    }
}
'@
}

function Get-PatrickDisplayIdentity {
    $controllers = @(Get-CimInstance -ClassName Win32_VideoController -Property PNPDeviceID,DriverVersion -OperationTimeoutSec 5 -ErrorAction Stop)
    if (!$controllers.Count) { throw 'No display adapter identity.' }
    $ids = foreach ($gpu in $controllers) {
        if (!$gpu.PNPDeviceID -or !$gpu.DriverVersion) { throw 'Unknown display driver.' }
        "$($gpu.PNPDeviceID)/$($gpu.DriverVersion)"
    }
    return (($ids | Sort-Object) -join '|')
}

function Get-PatrickWarmFingerprint($Shared,$Info,$Result) {
    $ErrorActionPreference = 'Stop'
    if ($Result.BlobScope -cnotmatch '^blobs-windows-v1-[0-9a-f]{64}-[0-9a-f]{16}-plain$') { return }
    $pipelines = "$($Shared.Runtime)\pipelines"
    $blobs = "$pipelines\$($Result.BlobScope)"
    $manifest = "$blobs\warm-manifest-v2.bin"
    $shaders = "$($Shared.Runtime)\shaders"
    $catalog = "$pipelines\created-pipelines.bin"
    $containers = "$pipelines\created-shaders.bin"
    $quad = "$pipelines\quad-pipelines.txt"
    $guarded = "$pipelines\warm-bad.txt"
    $v = $Info.EnvironmentVariables
    $settings = "$($v['LARP_DATA_DIR'])\7952987A\settings.ini"
    foreach ($item in $catalog,$containers,$quad,$guarded,$manifest,$shaders) { Assert-PlainPath $item }
    if ([IO.FileInfo]::new($catalog).Length -ne $Result.PipelineCatalogBytes -or
        [IO.FileInfo]::new($containers).Length -ne $Result.ShaderCatalogBytes) { return }

    # Only a digest of local device identifiers, paths and settings leaves this
    # function. Build, profile and scale are also checked against the receipt.
    $game = [IO.FileInfo]::new("$($v['LARP_GAME_DIR'])\game_scarlett_master.exe")
    $parts = @(
        'Navi-ready-v1'
        Get-PatrickDisplayIdentity
        $Info.FileName
        $Info.Arguments
        $game.Length
        $game.LastWriteTimeUtc.Ticks
        foreach ($name in ($v.Keys | Sort-Object)) {
            if ($name -like 'LARP_*' -and $name -ne 'LARP_DATA_DIR') { "$name=$($v[$name])" }
        }
        foreach ($file in $settings,$catalog,$containers,$manifest,"$env:WINDIR\System32\d3d12.dll") {
            (Get-FileHash -Algorithm SHA256 -LiteralPath $file).Hash
        }
        foreach ($file in $quad,$guarded) {
            if ([IO.File]::Exists($file)) { (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash }
            else { 'absent' }
        }
    )
    Initialize-PatrickInventory
    $parts += [PatrickNaviInventory]::Inspect($blobs,$shaders,$manifest)
    $hash = [Security.Cryptography.SHA256]::Create()
    try {
        $bytes = [Text.Encoding]::UTF8.GetBytes(($parts -join [char]0))
        return [BitConverter]::ToString($hash.ComputeHash($bytes)).Replace('-','')
    } finally { $hash.Dispose() }
}
