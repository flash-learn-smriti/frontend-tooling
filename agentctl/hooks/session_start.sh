#!/usr/bin/env zsh
# SessionStart hook for orchestrator agents: after a resume or a compaction, re-inject the
# brief the agent started from (its step, Decisions, lessons, earlier gate failures). On
# startup the brief is already the first prompt.
set -uo pipefail
input="$(cat)"
src="$(jq -r '.source // empty' <<<"$input" 2>/dev/null)"
[[ "$src" == "startup" ]] && exit 0
[[ -n "${AGENT_CONTEXT_FILE:-}" && -f "$AGENT_CONTEXT_FILE" ]] || exit 0
jq -n --arg s "$src" --rawfile c "$AGENT_CONTEXT_FILE" \
  '{hookSpecificOutput: {hookEventName: "SessionStart",
    additionalContext: ("Your workflow brief, re-injected after " + $s + ":\n\n" + $c)}}'
