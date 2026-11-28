$ErrorActionPreference = 'Stop'
$root = Join-Path $PSScriptRoot '..\..'
$module = Join-Path $root 'src\emblem'
$sizes = 16, 20, 24, 30, 32, 36, 40, 48, 60, 64, 72, 80, 96, 128, 256

function Write-IconTable([string]$set, [string]$folderName, [string]$function) {
    $source = Join-Path $root "assets\icon\$set"
    $target = Join-Path $module $folderName
    if (Test-Path $target) { Remove-Item -Recurse -Force $target }
    $arms = New-Object System.Collections.Generic.List[string]
    foreach ($scheme in Get-ChildItem $source -Directory | Sort-Object Name) {
        $folder = Join-Path $target $scheme.Name
        New-Item -ItemType Directory -Force $folder | Out-Null
        foreach ($size in $sizes) {
            Copy-Item (Join-Path $scheme.FullName "$size.png") (Join-Path $folder "$size.png")
            $arms.Add("        `"$($scheme.Name)/$size`" => embed(`"$folderName/$($scheme.Name)/$size.png`")")
        }
    }
    $lines = @("fn $function(scheme: str, size: i64) -> str {", '    match "{scheme}/{size}" {') + $arms + @('        _ => ""', '    }', '}')
    [System.IO.File]::WriteAllText((Join-Path $module "$($folderName)_table.low"), (($lines -join "`n") + "`n"))
}

Write-IconTable 'scheme' 'app_icon' 'app_icon_source'
Write-IconTable 'script' 'script_icon' 'script_icon_source'

$images = foreach ($size in $sizes) { , [System.IO.File]::ReadAllBytes((Join-Path $root "assets\icon\$size.png")) }
$ico = New-Object System.IO.MemoryStream
$writer = New-Object System.IO.BinaryWriter $ico
$writer.Write([uint16]0); $writer.Write([uint16]1); $writer.Write([uint16]$sizes.Count)
$offset = 6 + 16 * $sizes.Count
for ($i = 0; $i -lt $sizes.Count; $i++) {
    $side = [byte]($sizes[$i] % 256)
    $writer.Write($side); $writer.Write($side); $writer.Write([byte]0); $writer.Write([byte]0)
    $writer.Write([uint16]1); $writer.Write([uint16]32)
    $writer.Write([uint32]$images[$i].Length); $writer.Write([uint32]$offset)
    $offset += $images[$i].Length
}
foreach ($image in $images) { $writer.Write($image) }
$writer.Flush()
[System.IO.File]::WriteAllBytes((Join-Path $root 'assets\icon\datum.ico'), $ico.ToArray())
