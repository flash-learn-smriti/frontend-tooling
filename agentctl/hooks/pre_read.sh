#!/usr/bin/env zsh
# PreToolUse hook (Read) for orchestrator agents: a file the brief already holds in full is
# not read again, since each later turn would pay for it twice (W72). Exit 2 blocks the read
# and sends the reason back. A Read with an offset or a limit is a partial read and is allowed.
#   AGENT_INLINED_FILE  the brief's list: one absolute path per line (`StatePaths.inlined`)
set -uo pipefail
input="$(cat)"
list="${AGENT_INLINED_FILE:-}"
[[ -n "$list" && -f "$list" ]] || exit 0
file_path="$(jq -r '.tool_input.file_path // empty' <<<"$input" 2>/dev/null)"
[[ -z "$file_path" ]] && exit 0
partial="$(jq -r '((.tool_input.offset // null) != null) or ((.tool_input.limit // null) != null)' <<<"$input" 2>/dev/null)"
[[ "$partial" == "true" ]] && exit 0
[[ "$file_path" == /* || -z "${AGENT_WT:-}" ]] || file_path="$AGENT_WT/$file_path"
file_path="${file_path:A}"
listed() {
  grep -qxF -- "$1" "$list" && return 0
  local l
  while IFS= read -r l || [[ -n $l ]]; do
    [[ -n $l && ${l:A} == $1 ]] && return 0
  done <"$list"
  return 1
}
listed "$file_path" || exit 0
print -ru2 -- "Blocked: $file_path is already in your brief, in full. Use it from there."
exit 2
