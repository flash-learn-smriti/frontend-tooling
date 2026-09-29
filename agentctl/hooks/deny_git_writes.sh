#!/usr/bin/env bash
# PreToolUse hook (Bash) for workflow agents: git is read-only for them — the
# workflow commits through agentctl. Exit 2 blocks the command.
set -uo pipefail

cmd="$(jq -r '.tool_input.command // empty' 2>/dev/null)"
[[ -z "$cmd" ]] && exit 0

if grep -qE '(^|[;&|(]|\s)git\s+(-C\s+\S+\s+)?(commit|add|reset|checkout|switch|restore|stash|rebase|merge|cherry-pick|revert|push|pull|fetch|clean|rm|mv|tag|branch|worktree|am|apply)\b' <<< "$cmd"; then
  echo "Blocked: git is read-only for workflow agents (diff/status/log/show are fine). The workflow commits for you; to undo your own edit, edit the file back." >&2
  exit 2
fi
exit 0
