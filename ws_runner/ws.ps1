#!/usr/bin/env pwsh
# Windows launcher for ws_runner's bin/ws.dart, ws.sh's twin: runs a hash-keyed AOT exe when one matches the sources, else `dart run`.
# The host repo ws runs against is --root, else $WS_ROOT, else the nearest ancestor of the cwd holding .git, else the cwd.
# The exe cache lives in the host's .dart_tool/ws_runner and is keyed on ws_runner's own sources and lock, never on the host's.
# WS_AOT_BUILD=background (default) compiles detached, sync compiles first, 0 never compiles.
# ponytail: the key is hashed from every source on each run; ws.sh's stat memo isn't ported.
# ponytail: a lock older than 15 minutes is treated as stale and removed; a build killed mid-way leaves it until then.
$ErrorActionPreference = 'Stop'
$R = $PSScriptRoot

function Get-HostRoot([string[]] $argv) {
  $given = $null
  for ($i = 0; $i -lt $argv.Count; $i++) {
    if ($argv[$i] -eq '--root' -and $i + 1 -lt $argv.Count) { $given = $argv[$i + 1]; break }
    if ($argv[$i] -like '--root=*') { $given = $argv[$i].Substring(7); break }
  }
  if (-not $given) { $given = $env:WS_ROOT }
  if (-not $given) {
    $given = $PWD.Path
    $d = $PWD.Path
    while ($d) {
      if (Test-Path (Join-Path $d '.git')) { $given = $d; break }
      $d = Split-Path $d -Parent
    }
  }
  (Resolve-Path $given).Path
}

function Get-LockRoot {
  $d = $R
  while ($d -and -not (Test-Path (Join-Path $d 'pubspec.lock'))) { $d = Split-Path $d -Parent }
  if ($d) { $d } else { $R }
}

$ROOT = Get-HostRoot $args
$W = Get-LockRoot
$env:WS_ROOT = $ROOT

function Get-Key {
  $sha = [Security.Cryptography.SHA1]::Create()
  $stream = [IO.MemoryStream]::new()
  $add = { param([byte[]] $b) $stream.Write($b, 0, $b.Length) }
  & $add ([Text.Encoding]::UTF8.GetBytes((& dart --version 2>&1 | Out-String)))
  & $add ([Text.Encoding]::UTF8.GetBytes("$([Environment]::OSVersion.Platform) $env:PROCESSOR_ARCHITECTURE`n"))
  foreach ($f in @("$R/pubspec.yaml", "$W/pubspec.lock", "$W/.dart_tool/package_config.json")) {
    if (Test-Path $f) { & $add ([IO.File]::ReadAllBytes($f)) }
  }
  $files = Get-ChildItem -File -Recurse "$R/bin", "$R/lib" | ForEach-Object FullName | Sort-Object -CaseSensitive
  foreach ($f in $files) {
    & $add ([Text.Encoding]::UTF8.GetBytes("$f`n"))
    & $add ([IO.File]::ReadAllBytes($f))
  }
  ($sha.ComputeHash($stream.ToArray()) | ForEach-Object { $_.ToString('x2') }) -join ''
}

$D = Join-Path $ROOT '.dart_tool/ws_runner/bin'
$lock = Join-Path $D '.lock'

function Invoke-Build([string] $key) {
  $exe = Join-Path $D "ws-$key.exe"
  $tmp = "$exe.tmp.$PID"
  try {
    Push-Location $R
    & dart compile exe "$R/bin/ws.dart" -o $tmp *> $null
    $built = $LASTEXITCODE -eq 0
    Pop-Location
    if ($built -and (Get-Key) -eq $key) {
      Move-Item -Force $tmp $exe
      Get-ChildItem $D -Filter 'ws-*.exe' | Where-Object FullName -ne $exe | Remove-Item -ErrorAction SilentlyContinue
    }
  } finally {
    Remove-Item -ErrorAction SilentlyContinue $tmp
    Remove-Item -ErrorAction SilentlyContinue -Recurse $lock
  }
}

if ($env:WS_BUILD_CHILD) {
  $key = $env:WS_BUILD_CHILD
  Remove-Item Env:WS_BUILD_CHILD
  Invoke-Build $key
  exit 0
}

$KEY = Get-Key
$EXE = Join-Path $D "ws-$KEY.exe"

function Invoke-Exe {
  if (Test-Path $EXE) {
    $env:WS_BUILD_HASH = $KEY
    & $EXE @args
    exit $LASTEXITCODE
  }
}

Invoke-Exe @args

$mode = if ($env:WS_AOT_BUILD) { $env:WS_AOT_BUILD } else { 'background' }
if ($mode -ne '0') {
  New-Item -ItemType Directory -Force $D | Out-Null
  if ((Test-Path $lock) -and (Get-Item $lock).LastWriteTime -lt (Get-Date).AddMinutes(-15)) {
    Remove-Item -Recurse -ErrorAction SilentlyContinue $lock
  }
  $locked = $false
  try { New-Item -ItemType Directory $lock -ErrorAction Stop | Out-Null; $locked = $true } catch { }
  if ($locked) {
    if ($mode -eq 'sync') {
      Invoke-Build $KEY
      Invoke-Exe @args
    } else {
      $env:WS_BUILD_CHILD = $KEY
      Start-Process -WindowStyle Hidden -FilePath (Get-Process -Id $PID).Path `
        -ArgumentList @('-NoLogo', '-NoProfile', '-File', $PSCommandPath)
      Remove-Item Env:WS_BUILD_CHILD
    }
  }
}

$env:WS_BUILD_HASH = $KEY
& dart run "$R/bin/ws.dart" @args
exit $LASTEXITCODE
