param(
    [Parameter(Mandatory)][string]$Executable,
    [Parameter(Mandatory)][hashtable[]]$Calls,
    [string]$UserData,
    [int]$TimeoutSeconds = 30
)

$start = [System.Diagnostics.ProcessStartInfo]::new((Resolve-Path $Executable).Path, 'mcp')
$start.RedirectStandardInput = $true
$start.RedirectStandardOutput = $true
$start.UseShellExecute = $false
if ($UserData) { $start.Environment['DATUM_USER_DATA'] = $UserData }
$server = [System.Diagnostics.Process]::Start($start)

function Send-Request([int]$Id, [string]$Method, $Params) {
    $request = @{ jsonrpc = '2.0'; id = $Id; method = $Method; params = $Params } | ConvertTo-Json -Depth 10 -Compress
    $server.StandardInput.WriteLine($request)
    $server.StandardInput.Flush()
    $line = $server.StandardOutput.ReadLineAsync()
    if (-not $line.Wait([TimeSpan]::FromSeconds($TimeoutSeconds))) { throw "No reply to $Method within $TimeoutSeconds seconds." }
    $line.Result | ConvertFrom-Json
}

try {
    $initialized = Send-Request 0 'initialize' @{ protocolVersion = '2025-06-18'; capabilities = @{}; clientInfo = @{ name = 'mcp.ps1'; version = '1' } }
    if (-not $initialized.result) { throw "The server did not initialise: $($initialized | ConvertTo-Json -Compress)" }
    $id = 1
    foreach ($call in $Calls) {
        $arguments = if ($call.arguments) { $call.arguments } else { @{} }
        $reply = Send-Request $id 'tools/call' @{ name = $call.name; arguments = $arguments }
        [pscustomobject]@{ Tool = $call.name; Error = [bool]$reply.result.isError; Text = $reply.result.content[0].text }
        $id++
    }
} finally {
    $server.StandardInput.Close()
    if (-not $server.WaitForExit(5000)) { $server.Kill() }
}
