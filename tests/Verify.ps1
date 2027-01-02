$ErrorActionPreference = 'Stop'
foreach ($file in (Get-ChildItem launcher,tests -File -Filter *.ps1)) {
  $errorsFound = $null
  $null = [Management.Automation.Language.Parser]::ParseFile($file.FullName,[ref]$null,[ref]$errorsFound)
  if ($errorsFound.Count) { throw ($errorsFound -join [environment]::NewLine) }
}
& "$PSScriptRoot\..\launcher\Menu.ps1" -Check
$failed = @()
foreach ($name in 'Runtime','Shared','Shaders','Ready','Session','Geometry','Static','SharedCache','Workload','Capture','Report') {
  try { & "./tests/$name.ps1" }
  catch {
    Write-Host "$name failed. $_"
    Write-Host $_.ScriptStackTrace
    $failed += $name
  }
}
if ($failed.Count) { throw "Failed checks $failed" }
