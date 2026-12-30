[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[Parameter(Mandatory)][string]$Cache,[string[]]$DirectRows)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\..\test1\Storage.ps1"
$profilePath=Join-Path $Output 'active-profile.txt'
Assert-PlainPath $profilePath
if (![IO.File]::Exists($profilePath)) { return }
$meta=Get-Content -LiteralPath $profilePath -Raw | ConvertFrom-StringData
if ($meta.Generation -cne '59') { return }
$dir=Join-Path $Cache 'PatrickGeometry24'
$draw44=$null -ne $DirectRows -and $DirectRows.Length -gt 0
if ($draw44) {
    if ($meta.CaptureMode -cnotin 'Diagnostic','Clean' -or $meta.Rendering59 -cne 'Candidate') { return }
    $image=Join-Path $dir 'patrick-direct44.png'
} else {
    if ($meta.CaptureMode -cne 'Diagnostic' -or $meta.ProfileGpu -cne 'True' -or
        $meta.Static41 -cne 'Candidate' -or $meta.Proof35 -cne 'True') { return }
    $identity=Join-Path $Output 'patrick-visibility42.txt'
    Assert-PlainPath $identity
    if (![IO.File]::Exists($identity)) { return }
    $image=Join-Path $dir 'patrick-highlight42.png'
}
$root=[IO.Path]::GetFullPath($Output).TrimEnd([char[]]'\/')+[IO.Path]::DirectorySeparatorChar
if ([IO.Path]::GetFullPath($image).StartsWith($root,[StringComparison]::OrdinalIgnoreCase)) {
    throw 'Local highlights must stay outside the report.'
}
foreach ($path in $image,"$dir\pc-proof35.local","$dir\pc-proof37.local") { Assert-PlainPath $path }
# On the common no-hit path avoid the compiler, GDI+ and archive scans.
if (!$draw44 -and ([IO.FileInfo]::new($identity).Length -gt 4MB -or
    !([IO.File]::ReadAllText($identity) -cmatch ',[12],Stored,[0-9a-f]{16},[1-9][0-9]*,[1-9][0-9]*,[1-9][0-9]*,[1-9][0-9]*'))) { return }
if (!('Patrick.Test59.Highlight42' -as [type])) {
    Add-Type -AssemblyName System.Drawing
    if ($PSVersionTable.PSVersion.Major -le 5) {
        Add-Type -Path "$PSScriptRoot\Highlight42.cs" -ReferencedAssemblies 'System.dll','System.Core.dll','System.Drawing.dll'
    } else {
        Add-Type -Path "$PSScriptRoot\Highlight42.cs" -ReferencedAssemblies 'System.Drawing.Common.dll','System.Drawing.Primitives.dll','System.Collections.dll'
    }
}
$tmp=$image+'.'+[Guid]::NewGuid().ToString('N')+'.partial'
$old=$tmp+'.old'
try {
    $stamp=if ($draw44) {
        [Patrick.Test59.Highlight42]::Direct($DirectRows,$dir,$tmp)
    } else { [Patrick.Test59.Highlight42]::Render($identity,$dir,$tmp) }
    if (!$stamp) { return }
    Assert-PlainPath $image
    if ([IO.File]::Exists($image)) {
        [IO.File]::Replace($tmp,$image,$old)
        [IO.File]::Delete($old)
    } else { [IO.File]::Move($tmp,$image) }
    Write-Host "Patrick Render    Stored draw $stamp with passing samples. Local triangle projection saved to $image"
} finally { if ([IO.File]::Exists($tmp)) { [IO.File]::Delete($tmp) } }
