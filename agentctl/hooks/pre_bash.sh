#!/usr/bin/env bash
# PreToolUse hook (Bash) for orchestrator agents — the second layer behind the sandbox, and
# the one that explains itself. Exit 2 blocks the command and sends the reason back.
set -uo pipefail
cmd="$(jq -r '.tool_input.command // empty' 2>/dev/null)"
[[ -z "$cmd" ]] && exit 0
deny() { echo "Blocked: $1" >&2; exit 2; }
s='(^|[;&|(`{]|\$\(|[[:space:]])'

if grep -qE "${s}git([[:space:]]+-[Cc][[:space:]]+[^[:space:]]+)*[[:space:]]+(commit|add|reset|checkout|switch|restore|stash|rebase|merge|cherry-pick|revert|push|pull|fetch|clean|rm|mv|tag|branch|worktree|am|apply|config|update-index|update-ref|gc|prune|filter-branch|filter-repo|notes|submodule|init|clone|remote)\b" <<<"$cmd"; then
  deny "git is read-only for workflow agents (status, diff, log, show, blame, grep are fine). The workflow commits your work after its gate passes."
fi
grep -qE "${s}gh([[:space:]]|$)" <<<"$cmd" && deny "no gh — only the orchestrator talks to GitHub."
if grep -qE "${s}rm[[:space:]]+(-[a-zA-Z-]+[[:space:]]+)*-[a-zA-Z]*[rR][a-zA-Z]*([[:space:]]+-[a-zA-Z-]+)*[[:space:]]+[\"']?(/|~|\\\$HOME|\\.|\\.\\.|\\*|\\./\\*|/\\*)[\"']?/?([[:space:];&|]|$)" <<<"$cmd"; then
  deny "recursive rm of /, ~, . or * is never allowed."
fi
if grep -qE -- "--update-goldens|--write-baseline" <<<"$cmd"; then
  deny "golden images and benchmark baselines are rendered by the workflow (snap) or a human, never by an agent."
fi
if grep -qE "ENV=(prod|staging)|--dart-define=ENV=(prod|staging)|\.env\.(prod|staging)" <<<"$cmd"; then
  deny "the prod and staging environments are off limits."
fi

case " arbiter spec-reviewer quality-reviewer skeptic diagnostician scribe lesson-scribe " in
  *" ${AGENT_ROLE:-} "*)
    # Read-only roles: no redirects into files, and only reading commands.
    stripped="$(sed -E 's#[0-9&]?>+[[:space:]]*(/dev/null|&[0-9])##g' <<<"$cmd")"
    [[ "$stripped" == *">"* ]] && deny "you are read-only: no output redirection."
    grep -qE "(^|[[:space:]])(-exec|-execdir|-delete|-i)([[:space:]]|$)|sed[[:space:]]+-i" <<<"$cmd" &&
      deny "you are read-only: no -exec, -delete or in-place edits."
    while IFS= read -r seg; do
      first="$(awk '{print $1}' <<<"$seg")"
      [[ -z "$first" ]] && continue
      case "$first" in
        git|cat|head|tail|grep|rg|find|ls|wc|sed|awk|sort|uniq|diff|jq|echo|printf|pwd|tree|file|stat|cut|tr|basename|dirname|realpath|nl|column|true) ;;
        *) deny "you are read-only: '$first' is not a reading command." ;;
      esac
    done < <(sed -E 's/(\|\||&&|;|\|)/\n/g' <<<"$cmd")
    ;;
esac
exit 0
