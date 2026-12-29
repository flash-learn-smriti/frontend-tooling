#!/usr/bin/env zsh
# Launcher for ws_runner's bin/ws.dart: runs a hash-keyed AOT exe when one matches the sources, else `dart run`.
# The host repo ws runs against is --root, else $WS_ROOT, else the nearest ancestor of the cwd holding .git, else the cwd; ws_runner itself may live anywhere.
# The exe cache lives in the host's .dart_tool/ws_runner and is keyed on ws_runner's own sources and lock, never on the host's.
# WS_AOT_BUILD=background (default) compiles detached, sync compiles first, 0 never compiles.
# The key is memoised in .dart_tool/ws_runner/key-memo, valid only while a ctime/mtime/size/inode listing of every input and the SDK version files is unchanged.
# ponytail: an exe exiting 126 or 127 is rerun through dart run.
# ponytail: a lock older than 15 minutes is treated as stale and removed; a build killed mid-way leaves it until then.
R="$(cd "$(dirname "$0")" && pwd)"

host_root() {
  local a prev= given=
  for a in "$@"; do
    if [ "$prev" = --root ]; then
      given="$a"
      break
    fi
    case "$a" in --root=*) given="${a#--root=}" && break ;; esac
    prev="$a"
  done
  [ -n "$given" ] || given="$WS_ROOT"
  if [ -z "$given" ]; then
    given="$PWD"
    local d="$PWD"
    while [ "$d" != / ]; do
      if [ -e "$d/.git" ]; then
        given="$d"
        break
      fi
      d="$(dirname "$d")"
    done
  fi
  (cd "$given" 2>/dev/null && pwd)
}

lock_root() {
  local d="$R"
  while [ ! -f "$d/pubspec.lock" ] && [ "$d" != / ]; do
    d="$(dirname "$d")"
  done
  print -r -- "$d"
}

ROOT="$(host_root "$@")"
W="$(lock_root)"
export WS_ROOT="$ROOT"

if command -v sha1sum >/dev/null 2>&1; then
  sha() { sha1sum | cut -c1-40; }
else
  sha() { shasum -a 1 | cut -c1-40; }
fi

compute_key() {
  {
    dart --version 2>&1
    uname -sm
    cat "$R/pubspec.yaml" "$W/pubspec.lock"
    [ -f "$W/.dart_tool/package_config.json" ] && cat "$W/.dart_tool/package_config.json"
    find "$R/bin" "$R/lib" -type f | LC_ALL=C sort | while IFS= read -r f; do
      printf '%s\n' "$f"
      cat "$f"
    done
  } 2>/dev/null | sha
}

D="$ROOT/.dart_tool/ws_runner/bin"
MEMO="$ROOT/.dart_tool/ws_runner/key-memo"

stat_fingerprint() {
  local dart_bin d v found=
  dart_bin="$(command -v dart)" || return 1
  dart_bin="${dart_bin:A}"
  [ -n "$dart_bin" ] || return 1
  d="$(dirname "$dart_bin")"
  local versions=()
  for v in "$d/../version" "$d/cache/dart-sdk/version" "$d/../cache/dart-sdk/version"; do
    [ -f "$v" ] && versions+=("$v") && found=1
  done
  [ -n "$found" ] || return 1
  local sdk_bins=("$dart_bin")
  for v in "$d/cache/dart-sdk/bin/dart" "$d/../cache/dart-sdk/bin/dart"; do
    [ -f "$v" ] && sdk_bins+=("$v")
  done
  print -r -- "$dart_bin $OSTYPE $MACHTYPE"
  zmodload -F zsh/stat b:zstat
  local f st
  for f in ${(f)"$(find "$R/bin" "$R/lib" -print 2>/dev/null)"} "$R/pubspec.yaml" "$W/pubspec.lock" "$W/.dart_tool/package_config.json" "${versions[@]}" "${sdk_bins[@]}"; do
    zstat -F '%s.%N' -A st -- "$f" 2>/dev/null && print -r -- "${st[11]} ${st[10]} ${st[8]} ${st[2]} $f"
  done
}

cached_key() {
  local fp stamp now
  fp="$(stat_fingerprint)" || { compute_key; return; }
  stamp="$(printf '%s\n' "$fp" | sha)"
  if [ -f "$MEMO" ]; then
    local line
    read -r line <"$MEMO"
    if [ "${line%% *}" = "$stamp" ] && [ -n "${line#* }" ] && [ "${line#* }" != "$line" ]; then
      print -r -- "${line#* }"
      return
    fi
  fi
  now="$(date +%s)"
  local key
  key="$(compute_key)"
  if [ -n "$key" ] && printf '%s\n' "$fp" | awk -v now="$now" -v settle="${WS_KEY_MEMO_SETTLE:-2}" '{ if (int($1) + settle > now) bad = 1 } END { exit bad }' && mkdir -p "$ROOT/.dart_tool/ws_runner" 2>/dev/null; then
    printf '%s %s\n' "$stamp" "$key" >"$MEMO.tmp.$$" 2>/dev/null && mv -f "$MEMO.tmp.$$" "$MEMO" 2>/dev/null
    rm -f "$MEMO.tmp.$$"
  fi
  print -r -- "$key"
}

build() {
  local tmp="$EXE.tmp.$$"
  if (cd "$R" && dart compile exe "$R/bin/ws.dart" -o "$tmp") >/dev/null 2>&1 && [ "$(compute_key)" = "$KEY" ] && mv -f "$tmp" "$EXE"; then
    local old
    for old in "$D"/ws-*(N); do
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

KEY="$(cached_key)"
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
        (WS_BUILD_CHILD="$KEY" setsid zsh "$0" </dev/null >/dev/null 2>&1 &)
      elif command -v nohup >/dev/null 2>&1; then
        (WS_BUILD_CHILD="$KEY" nohup zsh "$0" </dev/null >/dev/null 2>&1 &)
      else
        (WS_BUILD_CHILD="$KEY" zsh "$0" </dev/null >/dev/null 2>&1 &)
      fi
    fi
  fi
fi

WS_BUILD_HASH="$KEY" exec dart run "$R/bin/ws.dart" "$@"
