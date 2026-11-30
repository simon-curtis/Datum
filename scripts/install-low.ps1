param([string]$Version = $env:LOW_VERSION)
$ErrorActionPreference = 'Stop'

if (-not $Version) {
    $workflow = Join-Path (Split-Path $PSScriptRoot) '.github/workflows/release.yml'
    $Version = (Select-String -Path $workflow -Pattern 'LOW_VERSION: (\S+)').Matches[0].Groups[1].Value
}

$bin = Join-Path $env:RUNNER_TEMP 'low'
gh release download $Version -R simon-curtis/lowlang -p low-windows-amd64.exe -D $bin
if ($LASTEXITCODE) { throw "Low $Version did not download" }
Rename-Item (Join-Path $bin 'low-windows-amd64.exe') 'low.exe'
Add-Content $env:GITHUB_PATH $bin
$Version
