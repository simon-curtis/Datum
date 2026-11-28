$compiler = 'low'
$alone = 'budget'
$rest = [System.Collections.Generic.List[string]]::new()
for ($i = 0; $i -lt $args.Count; $i++) {
    if ($args[$i] -eq '-Compiler' -and $i + 1 -lt $args.Count) {
        $i++
        $compiler = if (Test-Path $args[$i]) { (Resolve-Path $args[$i]).Path } else { $args[$i] }
    } else {
        $rest.Add("$($args[$i])")
    }
}

Set-Location (Join-Path (Split-Path $PSScriptRoot) 'src')
$code = 1
$gate = [System.Threading.Mutex]::new($false, 'Global\datum-low-test')
try {
    try { $null = $gate.WaitOne() } catch [System.Threading.AbandonedMutexException] { }
    if ($rest -contains '--run' -or $rest -contains '--list') {
        & $compiler test @rest
        $code = $LASTEXITCODE
    } else {
        & $compiler test @rest --skip $alone
        $code = $LASTEXITCODE
        & $compiler test @rest --run $alone --jobs 1
        if ($code -eq 0) { $code = $LASTEXITCODE }
    }
} catch {
    Write-Error "cannot run ${compiler}: $_"
} finally {
    $gate.ReleaseMutex()
    $gate.Dispose()
}
exit $code
