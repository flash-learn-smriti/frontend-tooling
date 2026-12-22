#!/usr/bin/env zsh
# Runs a command in the gate sandbox (bubblewrap): the worktree read-write except the
# workflow's own files and .git, its git dir and the pub cache read-only, the SDK
# behind a throw-away overlay, no network, /home and the user's sockets hidden, and a
# minimal environment. Under self hosting (AGENT_SELF_HOSTING=1) agentctl's own directory
# is read-write too, bar its analysis_options.yaml.
# Gates and hooks execute agent-written code (tests, build hooks), so nothing they run may
# reach outside the worktree or change what the orchestrator runs next.
#
#   AGENT_SDK=<resolved flutter or dart sdk> [AGENT_BIN_DIR=<dir>] [AGENT_CACHE_DIR=<dir>] run.sh <command> [args…]
#
# Run from inside the worktree; the current directory is kept. The orchestrator runs the
# copy committed at HEAD (StatePaths.toolingDir), never this file.
set -euo pipefail

SDK="${AGENT_SDK:?AGENT_SDK must be the resolved Flutter or Dart SDK root}"
WT="$(git rev-parse --show-toplevel)"
uid=$(id -u)
COMMON="$(cd "$(git rev-parse --git-common-dir)" && pwd -P)"

args=(
  --die-with-parent --new-session
  --unshare-net --unshare-ipc --unshare-pid --unshare-uts
  --ro-bind / / --dev /dev --proc /proc --tmpfs /tmp
  # Path sockets ignore --unshare-net: hide /run whole (D-Bus, systemd --user, docker,
  # podman, libvirt, screen). The binds below re-add anything the gates need, even
  # a worktree under /run/media.
  --tmpfs /run
  # GTK wants a private runtime dir.
  --perms 0700 --dir "/run/user/$uid"
)
# Other trees the gates never need. Every --tmpfs comes before the binds below that
# re-add what lives under it: the worktree, the git dir, the SDK and the caches. Only
# those that exist: bwrap can't create a mountpoint under the read-only root.
for d in /home /mnt /media /srv; do
  [[ -d "$d" ]] && args+=(--tmpfs "$d")
done
case "$HOME" in /home/*) ;; *) args+=(--tmpfs "$HOME") ;; esac
args+=(--bind "$WT" "$WT")
# Read-only: the orchestrator executes or trusts these outside any sandbox.
# AGENT_PROTECTED is protectedPaths of the host profile (agentctl.protected in its tooling.yaml);
# the default is the list the workflow was built on. .git is always read-only.
# bwrap can't mount on a symlink (CLAUDE.md -> AGENTS.md); its target is listed too.
protected=(${=AGENT_PROTECTED:-tool .claude .github docs justfile CLAUDE.md AGENTS.md melos.yaml analysis_options.yaml pubspec.yaml})
protected+=(.git)
for rel in "${protected[@]}"; do
  if [[ -e "$WT/$rel" && ! -L "$WT/$rel" ]]; then args+=(--ro-bind "$WT/$rel" "$WT/$rel"); fi
done
# agentctl and ws_runner outside the worktree (a checked-out tooling repo, a pinned clone):
# the gates run them, so they are visible, read-only.
for d in ${=AGENT_TOOLING_RO:-}; do
  [[ -d "$d" ]] && args+=(--ro-bind "$d" "$d")
done
# AGENT_AGENTCTL_DIR is agentctl's directory when it lives inside the worktree.
OWN=""
if [[ -n "${AGENT_AGENTCTL_DIR:-}" && "$AGENT_AGENTCTL_DIR" != /* && -d "$WT/$AGENT_AGENTCTL_DIR" ]]; then
  OWN="$WT/$AGENT_AGENTCTL_DIR"
fi
# Self hosting: a gate formats, fixes, generates and tests agentctl itself. Only its own
# directory opens up, never the protected directory above it; its analyzer config stays read-only.
if [[ "${AGENT_SELF_HOSTING:-}" == 1 && -n "$OWN" ]]; then
  args+=(--bind "$OWN" "$OWN")
  if [[ -e "$OWN/analysis_options.yaml" ]]; then
    args+=(--ro-bind "$OWN/analysis_options.yaml" "$OWN/analysis_options.yaml")
  fi
fi
# A workspace member agentctl: a workspace test run writes its build output,
# and a chain that touches it writes its coverage.
if [[ -n "$OWN" ]]; then
  for d in "$OWN/.dart_tool" "$OWN/build" "$OWN/coverage"; do
    mkdir -p "$d"
    args+=(--bind "$d" "$d")
  done
fi
# The orchestrator and the developer run this SDK and pub cache outside any sandbox: the
# SDK's writes land in a tmpfs overlay that dies with the sandbox, the cache is read-only
# (the orchestrator resolves dependencies, W59). Never fall back to a writable bind.
mkdir -p "$HOME/.pub-cache"
args+=(
  --ro-bind "$COMMON" "$COMMON"
  --overlay-src "$SDK" --tmp-overlay "$SDK"
  --ro-bind "$HOME/.pub-cache" "$HOME/.pub-cache"
)
# Analyzer, telemetry and tool-state caches: nothing needs them to persist.
for d in "$HOME/.dartServer" "$HOME/.dart-tool" "$HOME/.config/flutter"; do
  args+=(--tmpfs "$d")
done
# post_edit.sh's analysis cache (dart analyze --cache): read-write, and asked for by that hook
# alone, which runs only the analyzer. Gates never set it.
if [[ -n "${AGENT_ANALYSIS_CACHE:-}" ]]; then
  mkdir -p "$AGENT_ANALYSIS_CACHE"
  args+=(--bind "$AGENT_ANALYSIS_CACHE" "$AGENT_ANALYSIS_CACHE")
fi
if [[ -n "${AGENT_BIN_DIR:-}" ]]; then args+=(--ro-bind "$AGENT_BIN_DIR" "$AGENT_BIN_DIR"); fi
# The chain gate's result cache: written by the gate binary, read-write by necessity, and
# only ever a way to skip a test run whose inputs are unchanged (gate_cache.dart).
if [[ -n "${AGENT_CACHE_DIR:-}" ]]; then
  mkdir -p "$AGENT_CACHE_DIR"
  args+=(--bind "$AGENT_CACHE_DIR" "$AGENT_CACHE_DIR")
fi
# NixOS keeps no coreutils, git or zsh under /usr/bin: the system profile (zsh, git, just, jq,
# Xvfb ...) and the caller's read-only store dirs (native build tools that mise adds from
# `nix print-dev-env`) join the PATH, and nix-ld (the SDK's loader) stays reachable.
# Keep in step with sandboxPathFor in host_tools.dart.
sandbox_path="$SDK/bin:/usr/local/bin:/usr/bin:/bin"
if [[ -e /etc/NIXOS ]]; then
  sandbox_path+=":/run/current-system/sw/bin"
  for d in ${(s.:.)PATH}; do
    [[ $d == /nix/store/* && -d $d ]] && sandbox_path+=":$d"
  done
  [[ -d /run/current-system ]] && args+=(--ro-bind /run/current-system /run/current-system)
fi
args+=(
  --clearenv
  --setenv HOME "$HOME"
  --setenv XDG_RUNTIME_DIR "/run/user/$uid"
  --setenv PATH "$sandbox_path"
  --setenv LANG "${LANG:-C.UTF-8}"
  --setenv TERM dumb
  --setenv __NIXOS_SET_ENVIRONMENT_DONE 1
  --setenv CI true
  --setenv FLUTTER_SUPPRESS_ANALYTICS true
  --setenv PUB_CACHE "$HOME/.pub-cache"
  --chdir "$PWD"
)
if [[ -e /etc/NIXOS ]]; then
  for v in NIX_LD NIX_LD_LIBRARY_PATH LD_LIBRARY_PATH; do
    if [[ -n "${(P)v:-}" ]]; then args+=(--setenv "$v" "${(P)v}"); fi
  done
fi
for v in AGENT_TOPIC AGENT_CHAIN AGENT_STEP AGENT_ROLE AGENT_CACHE_DIR AGENT_SELF_HOSTING ENV \
  AGENTCTL_HOME AGENT_AGENTCTL_DIR AGENT_WS_RUNNER AGENT_PACKAGE_ROOTS AGENT_PROTECTED AGENT_SPECS_DIR AGENT_HOST_SDK AGENT_BASE_BRANCH; do
  if [[ -n "${(P)v:-}" ]]; then args+=(--setenv "$v" "${(P)v}"); fi
done

# Not exec: --die-with-parent is PR_SET_PDEATHSIG, which fires when the parent *thread* exits,
# and a multi-threaded caller (the Dart orchestrator) may launch us from a pool thread that
# retires mid-gate. This single-threaded zsh stays the parent, and forwards an interrupt.
set +e
bwrap "${args[@]}" -- "$@" &
child=$!
trap 'kill -TERM "$child" 2>/dev/null' INT TERM HUP
wait "$child"
rc=$?
# A trapped signal interrupts the first wait; collect the real exit code.
if kill -0 "$child" 2>/dev/null; then wait "$child"; rc=$?; fi
exit "$rc"
