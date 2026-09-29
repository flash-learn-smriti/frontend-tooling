#!/usr/bin/env bash
# Runs a command in the gate sandbox (bubblewrap): the worktree read-write, its git dir
# read-only, the Flutter SDK and Dart caches read-write, no network, $HOME and the user's
# sockets hidden, and a minimal environment. Gates and hooks execute agent-written code
# (tests, build hooks), so nothing they run may reach outside the worktree.
#
#   AGENT_SDK=<resolved flutter sdk> [AGENT_BIN_DIR=<dir>] run.sh <command> [args…]
#
# Run from inside the worktree; the current directory is kept.
set -euo pipefail

SDK="${AGENT_SDK:?AGENT_SDK must be the resolved Flutter SDK root}"
WT="$(git rev-parse --show-toplevel)"
COMMON="$(cd "$(git rev-parse --git-common-dir)" && pwd -P)"

args=(
  --die-with-parent --new-session
  --unshare-net --unshare-ipc --unshare-pid --unshare-uts
  --ro-bind / / --dev /dev --proc /proc --tmpfs /tmp
  --tmpfs "$HOME"
  # Path sockets ignore --unshare-net: hide /run whole (D-Bus, systemd --user, docker,
  # podman, libvirt, screen). The binds below re-add anything the gates need, even
  # a worktree under /run/media.
  --tmpfs /run
)
args+=(--bind "$WT" "$WT" --ro-bind "$COMMON" "$COMMON" --bind "$SDK" "$SDK")
for d in "$HOME/.pub-cache" "$HOME/.dartServer" "$HOME/.dart-tool" "$HOME/.config/flutter"; do
  mkdir -p "$d"
  args+=(--bind "$d" "$d")
done
if [[ -n "${AGENT_BIN_DIR:-}" ]]; then args+=(--ro-bind "$AGENT_BIN_DIR" "$AGENT_BIN_DIR"); fi
args+=(
  --clearenv
  --setenv HOME "$HOME"
  # Keep in step with sandboxPath in orchestrator/entry.dart.
  --setenv PATH "$SDK/bin:/usr/local/bin:/usr/bin:/bin"
  --setenv LANG "${LANG:-C.UTF-8}"
  --setenv TERM dumb
  --setenv CI true
  --setenv FLUTTER_SUPPRESS_ANALYTICS true
  --setenv PUB_CACHE "$HOME/.pub-cache"
  --chdir "$PWD"
)
for v in AGENT_TOPIC AGENT_CHAIN AGENT_STEP AGENT_ROLE ENV; do
  if [[ -n "${!v:-}" ]]; then args+=(--setenv "$v" "${!v}"); fi
done

# Not exec: --die-with-parent is PR_SET_PDEATHSIG, which fires when the parent *thread* exits,
# and a multi-threaded caller (the Dart orchestrator) may launch us from a pool thread that
# retires mid-gate. This single-threaded bash stays the parent, and forwards an interrupt.
set +e
bwrap "${args[@]}" -- "$@" &
child=$!
trap 'kill -TERM "$child" 2>/dev/null' INT TERM HUP
wait "$child"
status=$?
# A trapped signal interrupts the first wait; collect the real exit status.
if kill -0 "$child" 2>/dev/null; then wait "$child"; status=$?; fi
exit "$status"
