param(
    [string]$Compiler = 'low',
    [int]$Port = 8765,
    [int]$Patience = 120
)
$ErrorActionPreference = 'Stop'

$work = Join-Path ([System.IO.Path]::GetTempPath()) "datum-update-check-$PID"
$feed = Join-Path $work 'feed'
$install = Join-Path $work 'install'
$data = Join-Path $work 'data'
New-Item -ItemType Directory -Force $feed, $install, $data | Out-Null
$origin = "http://127.0.0.1:$Port"

function Wait-Until([scriptblock]$Condition, [string]$What) {
    $deadline = (Get-Date).AddSeconds($Patience)
    while (-not (& $Condition)) {
        if ((Get-Date) -gt $deadline) { throw "gave up waiting for $What" }
        Start-Sleep -Milliseconds 500
    }
}

function Stop-Installed {
    Get-Process datum -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "$install*" } | Stop-Process -Force
}

$server = $null
$previousData = $env:DATUM_USER_DATA
$previousKey = $env:DATUM_SIGNING_KEY
try {
    & $Compiler build -c release -o (Join-Path $work 'datum-release.exe') --subsystem console (Join-Path (Split-Path $PSScriptRoot) 'src/release')
    if ($LASTEXITCODE) { throw 'datum-release.exe did not build' }
    $pair = & (Join-Path $work 'datum-release.exe') keygen
    $env:DATUM_SIGNING_KEY = ($pair | Select-String 'Signing key[^:]*: (\S+)').Matches[0].Groups[1].Value
    $public = ($pair | Select-String 'Release key[^:]*: (\S+)').Matches[0].Groups[1].Value

    $local = @{ Compiler = $Compiler; Manifest = "$origin/latest.json"; Downloads = $origin; Key = $public }
    & (Join-Path $PSScriptRoot 'release.ps1') -Version 0.0.1-test.1 -Out (Join-Path $work 'old') @local
    & (Join-Path $PSScriptRoot 'release.ps1') -Version 0.0.1-test.2 -Out (Join-Path $work 'new') @local

    $offered = Join-Path $feed 'v0.0.1-test.2'
    New-Item -ItemType Directory -Force $offered | Out-Null
    Copy-Item (Join-Path $work 'new/datum.exe') $offered
    Copy-Item (Join-Path $work 'new/latest.json') $feed
    $newHash = (Get-FileHash (Join-Path $work 'new/datum.exe')).Hash
    $current = Join-Path $install 'datum.exe'
    Copy-Item (Join-Path $work 'old/datum.exe') $current

    $server = Start-Job -ArgumentList $feed, "$origin/" {
        param($root, $prefix)
        $listener = [System.Net.HttpListener]::new()
        $listener.Prefixes.Add($prefix)
        $listener.Start()
        while ($listener.IsListening) {
            $context = $listener.GetContext()
            $path = Join-Path $root ($context.Request.Url.AbsolutePath.TrimStart('/'))
            if (Test-Path $path -PathType Leaf) {
                $bytes = [System.IO.File]::ReadAllBytes($path)
                $context.Response.ContentLength64 = $bytes.Length
                $context.Response.OutputStream.Write($bytes, 0, $bytes.Length)
            } else {
                $context.Response.StatusCode = 404
            }
            $context.Response.Close()
        }
    }

    $env:DATUM_USER_DATA = $data
    $ready = Join-Path $data 'updates/ready.json'
    Start-Process $current
    Wait-Until { Test-Path $ready } 'test.1 to stage test.2'
    Write-Host 'test.1 downloaded and staged test.2'
    Stop-Installed
    Wait-Until { -not (Get-Process datum -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "$install*" }) } 'test.1 to close'

    $installer = Start-Process $current -PassThru
    Wait-Until { (Get-FileHash $current).Hash -eq $newHash } 'test.2 to replace test.1'
    Wait-Until { $installer.HasExited } 'test.1 to hand over to test.2'
    Wait-Until { -not (Test-Path $ready) } 'the staged update to be cleared'
    Wait-Until { -not (Test-Path (Join-Path $install 'datum.old')) } 'test.2 to remove datum.old'
    if (-not (Get-Process datum -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "$install*" -and $_.Id -ne $installer.Id })) { throw 'test.2 did not keep running' }
    Write-Host 'test.1 installed test.2, restarted into it, and test.2 removed datum.old'
    Write-Host 'PASS'
} finally {
    Stop-Installed
    if ($server) { Stop-Job $server; Remove-Job $server -Force }
    $env:DATUM_USER_DATA = $previousData
    $env:DATUM_SIGNING_KEY = $previousKey
    Start-Sleep -Seconds 1
    Remove-Item -Recurse -Force $work -ErrorAction SilentlyContinue
}
