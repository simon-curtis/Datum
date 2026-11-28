param(
    [Parameter(Mandatory)][string]$Version,
    [Parameter(Mandatory)][string]$Out,
    [string]$Compiler = 'low',
    [string]$Manifest,
    [string]$Downloads,
    [string]$Key,
    [string]$Channel = 'stable'
)
$ErrorActionPreference = 'Stop'

if ($Version -notmatch '^\d+\.\d+\.\d+(-[0-9A-Za-z.-]+)?$') { throw "$Version is not a semantic version such as 0.1.0" }
if (-not $env:DATUM_SIGNING_KEY) { throw 'DATUM_SIGNING_KEY is not set' }

$root = Split-Path $PSScriptRoot
$stampPath = Join-Path $root 'src/datum/release.json'
$original = Get-Content $stampPath -Raw
$stamp = $original | ConvertFrom-Json
$stamp.version = $Version
if ($Manifest) { $stamp.manifest = $Manifest }
if ($Downloads) { $stamp.downloads = $Downloads }
if ($Key) { $stamp.key = $Key }

$Out = [System.IO.Path]::GetFullPath($Out)
$tools = Join-Path $Out 'tools'
New-Item -ItemType Directory -Force $tools | Out-Null
$datum = Join-Path $Out 'datum.exe'
$signer = Join-Path $tools 'datum-release.exe'
$latest = Join-Path $Out 'latest.json'

Push-Location $root
try {
    $stamp | ConvertTo-Json | Set-Content $stampPath -NoNewline
    & $Compiler build -c release -o $datum ./src/datum
    if ($LASTEXITCODE) { throw 'datum.exe did not build' }
    & $Compiler build -c release -o $signer --subsystem console ./src/release
    if ($LASTEXITCODE) { throw 'datum-release.exe did not build' }
} finally {
    Set-Content $stampPath $original -NoNewline
    Pop-Location
}

& $signer manifest $datum --version $Version --channel $Channel --file "v$Version/datum.exe" --out $latest
if ($LASTEXITCODE) { throw 'the manifest was not signed' }
& $signer verify $latest $datum --public $stamp.key
if ($LASTEXITCODE) { throw 'the manifest does not verify against the release key built into datum.exe' }
