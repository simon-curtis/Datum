param(
    [Parameter(Position = 0)][string]$Query,
    [string]$File,
    [string]$Connection = $env:DATUM_CONNECTION,
    [string]$Executable = (Join-Path $PSScriptRoot '..\target\datum.exe')
)

$ErrorActionPreference = 'Stop'
if (-not $Connection) { throw 'Pass -Connection or set DATUM_CONNECTION.' }
if (-not $Query -and -not $File) { throw 'Pass a query or -File.' }
if (-not (Test-Path $Executable)) { throw "Build first: low build -o $Executable ./src/datum" }
$saved = $env:DATUM_CONNECTION
$env:DATUM_CONNECTION = $Connection
try {
    if ($File) { & $Executable run $File | Out-String -Stream } else { $Query | & $Executable run - | Out-String -Stream }
    $code = $LASTEXITCODE
} finally {
    $env:DATUM_CONNECTION = $saved
}
exit $code
