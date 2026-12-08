param([Parameter(ValueFromRemainingArguments=$true)][string[]]$RArgs)
$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot -Parent
$runtime = Join-Path $project '.tools\R\bin\Rscript.exe'
if (-not (Test-Path -LiteralPath $runtime)) {
  $runtime = (Get-Command Rscript -ErrorAction Stop).Source
}
$letter = @('T','U','V','W','X','Y','Z') | Where-Object { -not (Test-Path ($_ + ':\')) } | Select-Object -First 1
if (-not $letter) { throw 'No free temporary drive letter for the R path workaround.' }
$drive = $letter + ':'
subst $drive $project
if ($LASTEXITCODE -ne 0) { throw 'Could not create the temporary project path.' }
$previous = @{}
foreach ($key in @('TMPDIR','TMP','TEMP','RENV_PATHS_LIBRARY','RENV_PATHS_CACHE','LC_ALL')) { $previous[$key] = [Environment]::GetEnvironmentVariable($key) }
try {
  New-Item -ItemType Directory -Force -Path (Join-Path $project 'tmp\rtemp') | Out-Null
  $env:TMPDIR = $drive + '\tmp\rtemp'
  $env:TMP = $env:TMPDIR
  $env:TEMP = $env:TMPDIR
  $env:LC_ALL = 'English_United States.utf8'
  $env:RENV_PATHS_LIBRARY = Join-Path $project 'renv\library'
  $env:RENV_PATHS_CACHE = Join-Path $project '.R\cache'
  Push-Location $project
  & $runtime @RArgs
  $result = $LASTEXITCODE
  Pop-Location
} finally {
  foreach ($key in $previous.Keys) { [Environment]::SetEnvironmentVariable($key, $previous[$key]) }
  subst $drive /D
}
exit $result
