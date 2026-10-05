#!/usr/bin/env bash
# PreToolUse hook (Read) for orchestrator agents: a file the brief already holds in full is
# not read again, since each later turn would pay for it twice (W72). Exit 2 blocks the read
# and sends the reason back. A Read with an offset or a limit is a partial read and is allowed.
#   AGENT_INLINED_FILE  the brief's list: one absolute path per line (`StatePaths.inlined`)
set -uo pipefail
input="$(cat)"
list="${AGENT_INLINED_FILE:-}"
[[ -n "$list" && -f "$list" ]] || exit 0
path="$(jq -r '.tool_input.file_path // empty' <<<"$input" 2>/dev/null)"
[[ -z "$path" ]] && exit 0
partial="$(jq -r '((.tool_input.offset // null) != null) or ((.tool_input.limit // null) != null)' <<<"$input" 2>/dev/null)"
[[ "$partial" == "true" ]] && exit 0
[[ "$path" == /* || -z "${AGENT_WT:-}" ]] || path="$AGENT_WT/$path"
path="$(realpath -m "$path")"
grep -qxF -- "$path" "$list" || exit 0
echo "Blocked: $path is already in your brief, in full. Use it from there." >&2
exit 2
