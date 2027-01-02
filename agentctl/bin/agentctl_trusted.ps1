#!/usr/bin/env pwsh
# Starts agentctl for a topic: agentctl_trusted.ps1 <topic> <agentctl args...>
# Windows twin of agentctl_trusted.sh; see its header for the trusted-root contract.
# Exit 3: the base branch could not be fetched (infrastructure; run it again).
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false

$onWindows = [IO.Path]::DirectorySeparatorChar -eq '\'
$cmp = if ($onWindows) { [StringComparison]::OrdinalIgnoreCase } else { [StringComparison]::Ordinal }

function Write-Stderr { process { [Console]::Error.WriteLine([string]$_) } }

function Get-FullPath([string]$path) {
    $full = [IO.Path]::GetFullPath($path)
    $root = [IO.Path]::GetPathRoot($full)
    if ($full.Length -gt $root.Length) { $full = $full.TrimEnd('\', '/') }
    return $full
}

$home_ = Get-FullPath (Join-Path $PSScriptRoot '..')
$rootRaw = (& git rev-parse --show-toplevel)
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
$root = Get-FullPath ([string]$rootRaw)
$config = Join-Path $root 'tooling.yaml'

function Get-YamlValue([string]$section, [string]$key) {
    if (-not (Test-Path -LiteralPath $config -PathType Leaf)) { return '' }
    $inSection = $false
    $value = $null
    foreach ($line in ([IO.File]::ReadAllText($config) -split "`n")) {
        if ($line -cmatch '^[^ #\t]') {
            $inSection = ($section -ne '-') -and ($line -cmatch ('^' + $section + ':[ \t]*(#.*)?$'))
        }
        if ($section -eq '-' -and $line -cmatch ('^' + $key + ':')) {
            $value = $line -creplace ('^' + $key + ':[ \t]*'), ''
            break
        }
        if ($inSection -and $line -cmatch ('^[ \t]+' + $key + ':')) {
            $value = $line -creplace ('^[ \t]+' + $key + ':[ \t]*'), ''
            break
        }
    }
    if ($null -eq $value) { return '' }
    $value = $value -creplace '[ \t]+#.*$', ''
    $value = $value -creplace '^[''"]', ''
    $value = $value -creplace '[''"]$', ''
    return $value
}

$baseBranch = $env:AGENTCTL_BASE_BRANCH
if (-not $baseBranch) { $baseBranch = Get-YamlValue 'agentctl' 'base_branch' }
if (-not $baseBranch) { $baseBranch = 'dev' }
$specsDir = Get-YamlValue 'agentctl' 'specs_dir'
if (-not $specsDir) { $specsDir = 'docs/specs' }
$hostSelfHosting = Get-YamlValue 'agentctl' 'self_hosting'
$sdk = Get-YamlValue '-' 'sdk'

if ($home_.Equals($root, $cmp)) {
    $own = '.'
} elseif ($home_.StartsWith($root + [IO.Path]::DirectorySeparatorChar, $cmp)) {
    $own = $home_.Substring($root.Length + 1).Replace('\', '/')
} else {
    $own = '../outside'
}

if ($args.Count -lt 1) {
    [Console]::Error.WriteLine('usage: agentctl_trusted.ps1 <topic> <agentctl args...>')
    exit 2
}
$topic = [string]$args[0]
$rest = @($args | Select-Object -Skip 1)

function Test-SelfHosting {
    $text = & git show "HEAD:$specsDir/$topic/requirements.md" 2>$null
    if ($LASTEXITCODE -ne 0) { $text = @() }
    $n = 0
    $value = ''
    $closed = $false
    foreach ($raw in @($text)) {
        $n++
        $line = ([string]$raw).TrimEnd("`r")
        if ($n -eq 1) {
            if ($line -cne '---') { return $false }
        } elseif ($n -ge 3 -and $line.StartsWith('---', [StringComparison]::Ordinal)) {
            $closed = $true
            break
        } elseif (-not $value -and $line -cmatch '^self_hosting:[ \t]*(true|false)[ \t]*$') {
            $value = $Matches[1]
        }
    }
    if ($closed -and $value) { return $value -ceq 'true' }
    return $hostSelfHosting -ceq 'true'
}

if ($own.StartsWith('..', [StringComparison]::Ordinal)) {
    & dart run "$home_/bin/agentctl.dart" @rest
    exit $LASTEXITCODE
}
if (-not (Test-SelfHosting)) {
    & dart run "$own/bin/agentctl.dart" @rest
    exit $LASTEXITCODE
}

if ($topic -cnotmatch '\A[A-Za-z0-9][A-Za-z0-9_-]*\z') {
    [Console]::Error.WriteLine("agentctl_trusted: not a topic name: $topic")
    exit 2
}
if ($env:XDG_STATE_HOME) {
    $stateBase = $env:XDG_STATE_HOME
} elseif ($onWindows) {
    if (-not $env:LOCALAPPDATA) { throw 'LOCALAPPDATA is not set' }
    $stateBase = $env:LOCALAPPDATA
} else {
    if (-not $env:HOME) { throw 'HOME is not set' }
    $stateBase = Join-Path (Join-Path $env:HOME '.local') 'state'
}
$state = Join-Path (Join-Path $stateBase 'agentctl') $topic
$trusted = Join-Path $state 'trusted'
$exeName = if ($onWindows) { 'agentctl.exe' } else { 'agentctl' }
$bin = Join-Path (Join-Path $state 'trusted-bin') $exeName
$nullDevice = if ($onWindows) { 'NUL' } else { '/dev/null' }
$g = @('-c', 'core.fsmonitor=false', '-c', "core.hooksPath=$nullDevice")

& git fetch -q origin $baseBranch | Write-Stderr
if ($LASTEXITCODE -ne 0) {
    [Console]::Error.WriteLine("agentctl_trusted: git fetch origin $baseBranch failed; the trusted root needs it")
    exit 3
}
$base = & git merge-base HEAD "origin/$baseBranch"
if ($LASTEXITCODE -ne 0) {
    [Console]::Error.WriteLine("agentctl_trusted: HEAD has no merge-base with origin/$baseBranch")
    exit 1
}
$base = ([string]$base).Trim()

& git worktree prune
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
$reused = $false
if (Test-Path -LiteralPath (Join-Path $trusted '.git')) {
    & git @g -C $trusted checkout -q --force --detach $base | Write-Stderr
    if ($LASTEXITCODE -eq 0) {
        & git @g -C $trusted clean -q -ffd | Write-Stderr
        $reused = ($LASTEXITCODE -eq 0)
    }
}
if (-not $reused) {
    & git @g worktree remove --force $trusted *> $null
    Remove-Item -LiteralPath $trusted -Recurse -Force -ErrorAction SilentlyContinue
    & git worktree prune
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    New-Item -ItemType Directory -Force -Path $state | Out-Null
    & git @g worktree add -q --detach $trusted $base | Write-Stderr
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

Push-Location $trusted
try {
    if ($sdk -ceq 'dart') {
        & dart pub get --enforce-lockfile | Write-Stderr
    } else {
        & flutter pub get --enforce-lockfile | Write-Stderr
    }
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
} finally {
    Pop-Location
}

$stamp = "$bin.sha"
$current = ''
if (Test-Path -LiteralPath $stamp -PathType Leaf) {
    $current = [IO.File]::ReadAllText($stamp).TrimEnd("`n")
}
if (-not (Test-Path -LiteralPath $bin -PathType Leaf) -or $current -cne $base) {
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $bin) | Out-Null
    Remove-Item -LiteralPath $stamp -Force -ErrorAction SilentlyContinue
    $tmp = "$bin.tmp"
    Push-Location $trusted
    try {
        & dart compile exe "$own/bin/agentctl.dart" -o $tmp | Write-Stderr
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    } finally {
        Pop-Location
    }
    if (-not (Test-Path -LiteralPath $tmp) -and (Test-Path -LiteralPath "$tmp.exe")) {
        $tmp = "$tmp.exe"
    }
    Move-Item -LiteralPath $tmp -Destination $bin -Force
    [IO.File]::WriteAllText($stamp, "$base`n", [Text.UTF8Encoding]::new($false))
}

$env:AGENTCTL_HOME = Join-Path $root $own
$env:AGENT_TRUSTED_ROOT = $trusted
& $bin @rest
exit $LASTEXITCODE
