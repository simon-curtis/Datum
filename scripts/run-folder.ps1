param(
    [Parameter(Mandatory)][string]$Folder,
    [string]$Connection = $env:DATUM_CONNECTION,
    [string]$Executable = (Join-Path $PSScriptRoot '..\target\datum.exe'),
    [string]$Filter = '*.sql',
    [int]$Show = 3
)

$ErrorActionPreference = 'Stop'
$sql = Join-Path $PSScriptRoot 'sql.ps1'
foreach ($script in Get-ChildItem -LiteralPath $Folder -File -Filter $Filter | Sort-Object Name) {
    $log = [System.IO.Path]::ChangeExtension($script.FullName, '.log')
    $started = Get-Date
    & $sql -File $script.FullName -Connection $Connection -Executable $Executable | Set-Content -LiteralPath $log -Encoding utf8
    $code = $LASTEXITCODE
    $errors = @(Select-String -LiteralPath $log -Pattern '^Msg \d+, Level (1[1-9]|2\d)' | ForEach-Object Line)
    [pscustomobject]@{
        Script = $script.Name
        Exit = $code
        Errors = $errors.Count
        Seconds = [math]::Round(((Get-Date) - $started).TotalSeconds)
        Outcome = (Get-Content -LiteralPath $log -Tail 1)
        First = ($errors | Select-Object -First $Show) -join ' | '
    }
}
