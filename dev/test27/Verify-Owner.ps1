# Cache selection only. No runtime, game or driver required.
$ErrorActionPreference='Stop'
. "$PSScriptRoot\..\test1\Storage.ps1"
$original=$env:LOCALAPPDATA
$base=Join-Path $env:TEMP ('Patrick-owner-'+[Guid]::NewGuid().ToString('N'))
try {
    $env:LOCALAPPDATA=$base
    $prefix='3edca40b7952'
    $identity=[pscustomobject]@{DriverKnown=$true; Inputs='fixture'}
    $leaf='local-000000000001'
    function New-OwnerFixture([int]$Number) {
        $folder=New-TestCache "$prefix-PatrickUnified" $Number
        [IO.File]::WriteAllText("$folder\active.txt",$leaf)
        $dir="$folder\$leaf"
        [void][IO.Directory]::CreateDirectory("$dir\pipelines\blobs\11")
        [IO.File]::WriteAllText("$dir\patrick-index17.txt","Patrick17/2 fixture/test")
        [IO.File]::WriteAllText("$dir\patrick-preload.txt","ExitCode=0")
        [IO.File]::WriteAllBytes("$dir\pipelines\blobs\11\$('2'*30)",[byte[]]::new(40))
        return $folder
    }
    function Assert-Choice([int]$Test,[int]$Owner,[int]$Source) {
        $hint=Find-PatrickPipelineCache $Test $prefix -Hint
        $actual=Find-PatrickPipelineCache $Test $prefix $identity
        foreach ($r in $hint,$actual) {
            if (!$r -or $r.Owner -ne $Owner -or $r.Source -ne $Source) {
                throw "Test $Test expected source $Source and storage $Owner. Got $r"
            }
        }
        Write-Host "Test $Test selected $($actual.Label)"
    }
    $t24=New-OwnerFixture 24
    $t25=New-OwnerFixture 25
    Assert-Choice 27 25 25
    $run=Join-Path (Split-Path (Get-TestCacheRoot 26) -Parent) 'Runs\20261226-105155-840-0d6fbd'
    foreach ($folder in 'Runtime','Capture') { [void][IO.Directory]::CreateDirectory("$run\$folder") }
    @('Trial=PatrickUnified','Generation=26','ShaderCacheOwner=24',"CachePrefix=$prefix","CacheGeneration=$leaf") |
        Set-Content "$run\Runtime\active-profile.txt"
    Assert-Choice 27 25 25
    'Published' | Set-Content "$run\Capture\report-complete.txt"
    Assert-Choice 27 24 26
    $t26=New-OwnerFixture 26
    Assert-Choice 27 26 26
    'pending' | Set-Content "$t26\transfer25.txt"
    Assert-Choice 27 24 26
    [IO.File]::Delete("$t26\transfer25.txt")
    [IO.File]::WriteAllText("$t26\$leaf\patrick-index17.txt",'Patrick17/2 wrong/test')
    if ((Find-PatrickPipelineCache 27 $prefix $identity).Owner -ne 24) { throw 'Wrong input match' }
    [IO.File]::WriteAllText("$t26\$leaf\patrick-index17.txt",'Patrick17/2 fixture/test')
    $t27=New-OwnerFixture 27
    Assert-Choice 27 26 26
    Assert-Choice 28 27 27
    Assert-Choice 29 27 27
    $identity.DriverKnown=$false
    if (Find-PatrickPipelineCache 27 $prefix $identity) { throw 'Unknown driver accepted' }
    Write-Host 'Previous-generation cache selection passed.'
} finally {
    $env:LOCALAPPDATA=$original
    if ([IO.Directory]::Exists($base)) { [IO.Directory]::Delete($base,$true) }
}
