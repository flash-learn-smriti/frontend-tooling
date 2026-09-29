#!/usr/bin/env bash
# PreToolUse hook (Bash) for the runner agent: it may run agentctl and nothing else.
set -uo pipefail

cmd="$(jq -r '.tool_input.command // empty' 2>/dev/null)"
if [[ ! "$cmd" =~ ^dart\ run\ tool/agentctl/bin/agentctl\.dart\ [a-z-]+( [A-Za-z0-9_.-]+)*$ ]]; then
  echo "Blocked: the runner only runs 'dart run tool/agentctl/bin/agentctl.dart <gate> <args>' exactly as given." >&2
  exit 2
fi
exit 0
