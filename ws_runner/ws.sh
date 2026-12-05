#!/usr/bin/env bash
# Launcher for tool/ws_runner/bin/ws.dart: runs a hash-keyed AOT exe when one matches the sources, else `dart run`.
# WS_AOT_BUILD=background (default) compiles detached, sync compiles first, 0 never compiles.
# ponytail: an exe exiting 126 or 127 is rerun through dart run.
# ponytail: a lock older than 15 minutes is treated as stale and removed; a build killed mid-way leaves it until then.
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
R="$ROOT/tool/ws_runner"

if command -v sha1sum >/dev/null 2>&1; then
  sha() { sha1sum | cut -c1-40; }
else
  sha() { shasum -a 1 | cut -c1-40; }
fi

compute_key() {
  {
    dart --version 2>&1
    uname -sm
    cat "$R/pubspec.yaml" "$ROOT/pubspec.lock"
    [ -f "$ROOT/.dart_tool/package_config.json" ] && cat "$ROOT/.dart_tool/package_config.json"
    find "$R/bin" "$R/lib" -type f | LC_ALL=C sort | while IFS= read -r f; do
      printf '%s\n' "$f"
      cat "$f"
    done
  } 2>/dev/null | sha
}

D="$ROOT/.dart_tool/ws_runner/bin"

build() {
  local tmp="$EXE.tmp.$$"
  if (cd "$ROOT" && dart compile exe tool/ws_runner/bin/ws.dart -o "$tmp") >/dev/null 2>&1 && [ "$(compute_key)" = "$KEY" ] && mv -f "$tmp" "$EXE"; then
    local old
    for old in "$D"/ws-*; do
      [ "$old" = "$EXE" ] || rm -f "$old"
    done
  fi
  rm -f "$tmp"
  rmdir "$D/.lock" 2>/dev/null
}

if [ -n "$WS_BUILD_CHILD" ]; then
  KEY="$WS_BUILD_CHILD"
  EXE="$D/ws-$KEY"
  unset WS_BUILD_CHILD
  build
  exit 0
fi

KEY="$(compute_key)"
EXE="$D/ws-$KEY"

run_exe() {
  if [ -f "$EXE" ] && [ -x "$EXE" ]; then
    WS_BUILD_HASH="$KEY" "$EXE" "$@"
    local rc=$?
    if [ "$rc" != 126 ] && [ "$rc" != 127 ]; then
      exit "$rc"
    fi
  fi
}

run_exe "$@"

MODE="${WS_AOT_BUILD:-background}"
if [ "$MODE" != 0 ] && mkdir -p "$D" 2>/dev/null && [ -w "$D" ]; then
  if [ -d "$D/.lock" ] && [ -n "$(find "$D/.lock" -maxdepth 0 -mmin +15 2>/dev/null)" ]; then
    rmdir "$D/.lock" 2>/dev/null
  fi
  if mkdir "$D/.lock" 2>/dev/null; then
    if [ "$MODE" = sync ]; then
      build
      run_exe "$@"
    else
      if command -v setsid >/dev/null 2>&1; then
        (WS_BUILD_CHILD="$KEY" setsid bash "$0" </dev/null >/dev/null 2>&1 &)
      elif command -v nohup >/dev/null 2>&1; then
        (WS_BUILD_CHILD="$KEY" nohup bash "$0" </dev/null >/dev/null 2>&1 &)
      else
        (WS_BUILD_CHILD="$KEY" bash "$0" </dev/null >/dev/null 2>&1 &)
      fi
    fi
  fi
fi

WS_BUILD_HASH="$KEY" exec dart run "$ROOT/tool/ws_runner/bin/ws.dart" "$@"
