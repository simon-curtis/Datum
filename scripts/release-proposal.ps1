param(
    [string]$Build,
    [string]$Low,
    [string]$Label = 'release-proposal',
    [switch]$DryRun
)
$ErrorActionPreference = 'Stop'

function Get-Baseline {
    git tag --list 'v*' --sort=-v:refname | Where-Object { $_ -match '^v\d+\.\d+\.\d+$' } | Select-Object -First 1
}

function Get-Commits([string]$Baseline) {
    $range = if ($Baseline) { "$Baseline..HEAD" } else { 'HEAD' }
    $log = git log --format='%h%x1f%s%x1f%b%x1e' $range
    if ($LASTEXITCODE) { throw "git log $range failed" }
    ($log -join "`n") -split "\x1e" | Where-Object { $_.Trim() } | ForEach-Object { ConvertTo-Commit $_ }
}

function ConvertTo-Commit([string]$Record) {
    $sha, $subject, $body = $Record.Trim() -split "\x1f", 3
    $match = [regex]::Match($subject, '^(?<type>[a-z]+)(\([^)]*\))?(?<bang>!)?:\s*(?<text>.+)$')
    [pscustomobject]@{
        Sha      = $sha
        Type     = if ($match.Success) { $match.Groups['type'].Value } else { '' }
        Text     = if ($match.Success) { $match.Groups['text'].Value } else { $subject }
        Breaking = $match.Groups['bang'].Success -or $body -match '(?m)^BREAKING[ -]CHANGE:'
    }
}

function Get-Bump($Commits, [version]$Current) {
    if ($Commits | Where-Object Breaking) { return $(if ($Current.Major -eq 0) { 'minor' } else { 'major' }) }
    if ($Commits | Where-Object Type -eq 'feat') { return 'minor' }
    if ($Commits | Where-Object Type -in 'fix', 'perf') { return 'patch' }
}

function Step-Version([version]$Current, [string]$Bump) {
    switch ($Bump) {
        'major' { "$($Current.Major + 1).0.0" }
        'minor' { "$($Current.Major).$($Current.Minor + 1).0" }
        'patch' { "$($Current.Major).$($Current.Minor).$($Current.Build + 1)" }
    }
}

function Format-Section([string]$Heading, $Commits) {
    if (-not $Commits) { return }
    "### $Heading"
    $Commits | ForEach-Object { "- $($_.Text) ($($_.Sha))" }
    ''
}

function Format-Proposal($Commits, [string]$Baseline, [string]$Version, [string]$Bump) {
    $head = git rev-parse --short HEAD
    $since = if ($Baseline) { "since ``$Baseline``" } else { 'in all' }
    if ($Build -eq 'failure') {
        "Hold: ``datum.exe`` does not build with Low ``$Low`` at $head, as [the proposal run]($env:GITHUB_SERVER_URL/$env:GITHUB_REPOSITORY/actions/runs/$env:GITHUB_RUN_ID) shows. Fix the build before tagging."
    } else {
        $count = @($Commits).Count
        "Release ``v$Version`` ($Bump): $count $(if ($count -eq 1) { 'commit' } else { 'commits' }) $since."
    }
    ''
    if ($Build -eq 'success') { "``datum.exe`` builds with Low ``$Low`` at $head."; '' }
    Format-Section 'Breaking' ($Commits | Where-Object Breaking)
    Format-Section 'Features' ($Commits | Where-Object { $_.Type -eq 'feat' -and -not $_.Breaking })
    Format-Section 'Fixes' ($Commits | Where-Object { $_.Type -in 'fix', 'perf' -and -not $_.Breaking })
    if ($Build -ne 'failure') {
        '```'
        "git tag v$Version $head && git push origin v$Version"
        '```'
    }
}

function Get-OpenProposal {
    gh issue list --label $Label --state open --json number --jq '.[0].number'
}

function Publish-Proposal([string]$Title, [string[]]$Body) {
    $file = New-TemporaryFile
    Set-Content -Path $file -Value ($Body -join "`n") -Encoding utf8NoBOM
    try {
        gh label create $Label --color 0e8a16 --description 'The next release, as the commits since the last tag propose it' --force | Out-Null
        $open = Get-OpenProposal
        if ($open) {
            gh issue edit $open --title $Title --body-file $file | Out-Null
        } else {
            gh issue create --title $Title --label $Label --body-file $file | Out-Null
        }
        if ($LASTEXITCODE) { throw 'the proposal issue did not update' }
    } finally {
        Remove-Item $file
    }
}

function Close-Proposal([string]$Reason) {
    $open = Get-OpenProposal
    if (-not $open) { return }
    gh issue close $open --comment $Reason | Out-Null
    if ($LASTEXITCODE) { throw "issue $open did not close" }
}

$baseline = Get-Baseline
$current = if ($baseline) { [version]$baseline.TrimStart('v') } else { [version]'0.0.0' }
$commits = @(Get-Commits $baseline)
$bump = Get-Bump $commits $current
if (-not $bump) {
    $reason = "Nothing to release since ``$baseline``: no feat, fix, perf or breaking commits."
    if ($DryRun) { $reason } else { Close-Proposal $reason }
    return
}

$version = Step-Version $current $bump
$body = Format-Proposal $commits $baseline $version $bump
$title = "Release v$version"
if ($DryRun) {
    $title
    $body
} else {
    Publish-Proposal $title $body
}
