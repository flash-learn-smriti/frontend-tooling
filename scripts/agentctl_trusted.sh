#!/usr/bin/env bash
# Starts agentctl for a topic: tool/agentctl_trusted.sh <topic> <agentctl args…>
#
# Without `self_hosting: true` in the requirements committed at HEAD it runs the
# worktree's agentctl, as always. With it, agentctl comes from the trusted root:
# a detached checkout of `git merge-base HEAD origin/dev` under the topic's state
# dir, which no agent wrote (docs/guides/planning.md, "Self hosting"). It lives
# outside tool/agentctl so that it stays protected there.
# Exit 3: dev could not be fetched (infrastructure; run it again).
set -euo pipefail

if [[ $# -lt 1 ]]; then
  echo "usage: agentctl_trusted.sh <topic> <agentctl args…>" >&2
  exit 2
fi
topic=$1
shift

# frontmatterFlag (tool/agentctl/lib/src/plan/domain/spec.dart), line by line: the document
# opens with `---`, the front ends at the first later line (the third on) that
# starts with `---`, and the first `self_hosting: true|false` line inside decides.
self_hosting() {
  local tab=$'\t' line n=0 value= closed=
  local re="^self_hosting:[ ${tab}]*(true|false)[ ${tab}]*\$"
  while IFS= read -r line || [[ -n $line ]]; do
    n=$((n + 1))
    line=${line%$'\r'}
    if ((n == 1)); then
      [[ $line == --- ]] || return 1
    elif ((n >= 3)) && [[ $line == ---* ]]; then
      closed=1
      break
    elif [[ -z $value && $line =~ $re ]]; then
      value=${BASH_REMATCH[1]}
    fi
  done < <(git show "HEAD:docs/specs/$topic/requirements.md" 2>/dev/null || true)
  [[ -n $closed && $value == true ]]
}

if ! self_hosting; then
  exec dart run tool/agentctl/bin/agentctl.dart "$@"
fi

[[ $topic =~ ^[A-Za-z0-9][A-Za-z0-9_-]*$ ]] || {
  echo "agentctl_trusted: not a topic name: $topic" >&2
  exit 2
}
state=${XDG_STATE_HOME-${HOME:?HOME is not set}/.local/state}/agentctl/$topic
trusted=$state/trusted
bin=$state/trusted-bin/agentctl
# Nothing here may write to stdout: recipes pipe agentctl's output into jq.
g=(git -c core.fsmonitor=false -c core.hooksPath=/dev/null)

git fetch -q origin dev >&2 || {
  echo "agentctl_trusted: git fetch origin dev failed; the trusted root needs it" >&2
  exit 3
}
base=$(git merge-base HEAD origin/dev) || {
  echo "agentctl_trusted: HEAD has no merge-base with origin/dev" >&2
  exit 1
}

git worktree prune
if ! { [[ -e $trusted/.git ]] \
  && "${g[@]}" -C "$trusted" checkout -q --force --detach "$base" \
  && "${g[@]}" -C "$trusted" clean -q -ffd; } >&2; then
  "${g[@]}" worktree remove --force "$trusted" >/dev/null 2>&1 || true
  rm -rf "$trusted"
  git worktree prune
  mkdir -p "$state"
  "${g[@]}" worktree add -q --detach "$trusted" "$base" >&2
fi

(cd "$trusted" && flutter pub get --enforce-lockfile) >&2

if [[ ! -x $bin || $(cat "$bin.sha" 2>/dev/null || true) != "$base" ]]; then
  mkdir -p "$(dirname "$bin")"
  rm -f "$bin.sha"
  (cd "$trusted" && dart compile exe tool/agentctl/bin/agentctl.dart -o "$bin.tmp") >&2
  mv -f "$bin.tmp" "$bin"
  printf '%s\n' "$base" >"$bin.sha"
fi

AGENT_TRUSTED_ROOT=$trusted exec "$bin" "$@"
