param(
    [string]$Folder = (Join-Path $env:LOCALAPPDATA 'Programs\Datum'),
    [switch]$Uninstall
)

& {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

    $releases = 'https://github.com/simon-curtis/Datum/releases'
    $Folder = [IO.Path]::GetFullPath($ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Folder))
    $program = Join-Path $Folder 'datum.exe'
    $shortcut = Join-Path ([Environment]::GetFolderPath('Programs')) 'Datum.lnk'
    $classes = 'HKCU:\Software\Classes'

    function Assert-NotRunning {
        $running = Get-Process -Name datum -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $program }
        if ($running) { throw "Datum is running from $program. Close it, then run this again." }
    }

    function Save-Release([string]$Temp) {
        $manifestPath = Join-Path $Temp 'latest.json'
        Invoke-WebRequest -UseBasicParsing "$releases/latest/download/latest.json" -OutFile $manifestPath
        $manifest = Get-Content $manifestPath -Raw | ConvertFrom-Json
        if ($manifest.file -notmatch '^v[0-9A-Za-z.+-]+/datum\.exe$') { throw "The release manifest names an unexpected file, $($manifest.file)." }

        $download = Join-Path $Temp 'datum.exe'
        Invoke-WebRequest -UseBasicParsing "$releases/download/$($manifest.file)" -OutFile $download
        $size = (Get-Item $download).Length
        $hash = (Get-FileHash $download -Algorithm SHA256).Hash
        if ($size -ne $manifest.size -or $hash -ne $manifest.sha256) { throw "The downloaded datum.exe does not match the release manifest, so it was not installed." }
        [pscustomobject]@{ Version = $manifest.version; Path = $download }
    }

    function New-Shortcut {
        $link = (New-Object -ComObject WScript.Shell).CreateShortcut($shortcut)
        $link.TargetPath = $program
        $link.WorkingDirectory = $Folder
        $link.Description = 'A desktop SQL client for PostgreSQL and SQL Server'
        $link.Save()
    }

    function Install-Datum {
        Assert-NotRunning
        $temp = Join-Path ([IO.Path]::GetTempPath()) "datum-$([Guid]::NewGuid())"
        New-Item -ItemType Directory $temp | Out-Null
        try {
            $release = Save-Release $temp
            New-Item -ItemType Directory -Force $Folder | Out-Null
            Copy-Item $release.Path $program -Force
            Remove-Item (Join-Path $Folder 'datum.old') -Force -ErrorAction SilentlyContinue
            New-Shortcut
            Write-Host "Datum $($release.Version) is installed in $Folder. Start it from the Start menu; it keeps itself up to date."
        } finally {
            Remove-Item $temp -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    function Test-ExplorerEntriesOurs {
        $entry = Get-ItemProperty -LiteralPath "$classes\Applications\datum.exe\shell\open\command" -ErrorAction SilentlyContinue
        [string]$command = if ($entry) { $entry.'(default)' } else { '' }
        $command.StartsWith("`"$program`"", [StringComparison]::OrdinalIgnoreCase)
    }

    function Remove-ExplorerEntries {
        if (-not (Test-ExplorerEntriesOurs)) { return }
        foreach ($key in 'Applications\datum.exe', 'Datum.SqlScript', 'Datum.Workspace', 'Directory\shell\Datum', 'Directory\Background\shell\Datum') {
            Remove-Item -LiteralPath "$classes\$key" -Recurse -Force -ErrorAction SilentlyContinue
        }
        Remove-ItemProperty -LiteralPath "$classes\.sql\OpenWithProgids" -Name 'Datum.SqlScript' -ErrorAction SilentlyContinue
        Remove-ItemProperty -LiteralPath "$classes\.code-workspace\OpenWithProgids" -Name 'Datum.Workspace' -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath (Join-Path $env:LOCALAPPDATA 'Datum\icons') -Recurse -Force -ErrorAction SilentlyContinue
    }

    function Uninstall-Datum {
        Assert-NotRunning
        Remove-ExplorerEntries
        if ((Test-Path -LiteralPath $shortcut) -and (New-Object -ComObject WScript.Shell).CreateShortcut($shortcut).TargetPath -eq $program) {
            Remove-Item -LiteralPath $shortcut -Force
        }
        foreach ($file in 'datum.exe', 'datum.old') {
            Remove-Item -LiteralPath (Join-Path $Folder $file) -Force -ErrorAction SilentlyContinue
        }
        if (Test-Path -LiteralPath $program) { throw "$program could not be removed. Close anything using it, then run this again." }
        if ((Test-Path -LiteralPath $Folder) -and -not (Get-ChildItem -LiteralPath $Folder -Force)) { Remove-Item -LiteralPath $Folder -Force }
        Write-Host "Datum is uninstalled. Its settings and history stay in $env:APPDATA\Datum; delete that folder to remove them too."
    }

    if ($Uninstall) { Uninstall-Datum } else { Install-Datum }
}
