#!/usr/bin/env bash
# Starts agentctl for a topic: agentctl_trusted.sh <topic> <agentctl args…>
#
# Without `self_hosting: true` in the requirements committed at HEAD (or in the host's
# `agentctl:` section of tooling.yaml) it runs the worktree's agentctl, as always. With it,
# agentctl comes from the trusted root: a detached checkout of `git merge-base HEAD
# origin/<base branch>` under the topic's state dir, which no agent wrote (the workflow's
# self hosting doc). Run from inside the host repo; the host's `agentctl:` section of
# tooling.yaml names the base branch (default dev), the specs directory (default
# docs/specs) and, via `sdk:`, which `pub get` resolves the trusted checkout. The script
# finds agentctl as its own package: it lives in agentctl's bin/.
# Exit 3: the base branch could not be fetched (infrastructure; run it again).
set -euo pipefail

home="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
root="$(git rev-parse --show-toplevel)"
config="$root/tooling.yaml"

# A scalar of the `agentctl:` section, or of the top level when the section is `-`.
yaml_value() {
  local section=$1 key=$2
  [[ -f $config ]] || return 0
  awk -v section="$section" -v key="$key" '
    /^[^ #\t]/ { in_section = (section != "-" && $0 ~ "^" section ":[ \t]*(#.*)?$") }
    section == "-" && $0 ~ "^" key ":" { sub("^" key ":[ \t]*", ""); print; exit }
    in_section && $0 ~ "^[ \t]+" key ":" { sub("^[ \t]+" key ":[ \t]*", ""); print; exit }
  ' "$config" | sed -E "s/[ \t]+#.*$//; s/^['\"]//; s/['\"]$//"
}

base_branch="${AGENTCTL_BASE_BRANCH:-$(yaml_value agentctl base_branch)}"
base_branch="${base_branch:-dev}"
specs_dir="$(yaml_value agentctl specs_dir)"
specs_dir="${specs_dir:-docs/specs}"
host_self_hosting="$(yaml_value agentctl self_hosting)"
sdk="$(yaml_value - sdk)"
own="$(realpath --relative-to="$root" "$home")"

if [[ $# -lt 1 ]]; then
  echo "usage: agentctl_trusted.sh <topic> <agentctl args…>" >&2
  exit 2
fi
topic=$1
shift

# frontmatterFlag (lib/src/plan/domain/spec.dart in agentctl), line by line: the document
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
  done < <(git show "HEAD:$specs_dir/$topic/requirements.md" 2>/dev/null || true)
  if [[ -n $closed && -n $value ]]; then [[ $value == true ]]; else [[ $host_self_hosting == true ]]; fi
}

if [[ $own == ..* ]]; then
  exec dart run "$home/bin/agentctl.dart" "$@"
fi
if ! self_hosting; then
  exec dart run "$own/bin/agentctl.dart" "$@"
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

git fetch -q origin "$base_branch" >&2 || {
  echo "agentctl_trusted: git fetch origin $base_branch failed; the trusted root needs it" >&2
  exit 3
}
base=$(git merge-base HEAD "origin/$base_branch") || {
  echo "agentctl_trusted: HEAD has no merge-base with origin/$base_branch" >&2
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

if [[ $sdk == dart ]]; then
  (cd "$trusted" && dart pub get --enforce-lockfile) >&2
else
  (cd "$trusted" && flutter pub get --enforce-lockfile) >&2
fi

if [[ ! -x $bin || $(cat "$bin.sha" 2>/dev/null || true) != "$base" ]]; then
  mkdir -p "$(dirname "$bin")"
  rm -f "$bin.sha"
  (cd "$trusted" && dart compile exe "$own/bin/agentctl.dart" -o "$bin.tmp") >&2
  mv -f "$bin.tmp" "$bin"
  printf '%s\n' "$base" >"$bin.sha"
fi

AGENT_TRUSTED_ROOT=$trusted exec "$bin" "$@"
