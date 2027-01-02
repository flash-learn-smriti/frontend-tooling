#!/usr/bin/env zsh
# PostToolUse hook (Edit|Write|MultiEdit) for interactive sessions: run the custom lint rules
# (smriti/*) over the edited Dart file or analysis_options.yaml and hand the violations back — the same output
# agentctl's hooks/post_edit.sh gives orchestrator agents, which run that hook instead.
set -uo pipefail
[[ -n "${AGENT_WT:-}" ]] && exit 0
file="$(jq -r '.tool_input.file_path // empty' 2>/dev/null)"
[[ ( "$file" == *.dart || "$file" == */analysis_options.yaml ) && -f "$file" ]] || exit 0
cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0
out="$("$(zsh tool/tooling.sh 2>/dev/null)/ws_runner/ws.sh" lint --file "$file" 2>/dev/null)"
[[ -z "$out" ]] && exit 0
jq -n --arg m "$(head -21 <<<"$out")" \
  '{hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: $m}}'
