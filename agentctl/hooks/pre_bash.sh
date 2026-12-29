#!/usr/bin/env zsh
# PreToolUse hook (Bash) for orchestrator agents — the second layer behind the sandbox, and
# the one that explains itself. Exit 2 blocks the command and sends the reason back.
set -uo pipefail
self_home=${${(%):-%x}:A:h:h}
cmd="$(jq -r '.tool_input.command // empty' 2>/dev/null)"
[[ -z "$cmd" ]] && exit 0
listed() {
  grep -qxF -- "$1" "$list" && return 0
  local l
  while IFS= read -r l || [[ -n $l ]]; do
    [[ -n $l && ${l:A} == $1 ]] && return 0
  done <"$list"
  return 1
}
deny() { print -ru2 -- "Blocked: $1"; exit 2; }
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
if grep -qE "${s}(flutter|dart)[[:space:]]+(pub|packages)[[:space:]]+(get|add|remove|upgrade|downgrade)\b" <<<"$cmd"; then
  deny "dependencies and versions are the plan's: the workflow applied this step's deps: and version:. If the work needs a dependency the step doesn't declare, end with test_dispute naming it."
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
  *)
    # Writer roles: every line a command prints is re-sent on each later turn
    # (W54), so tests and codegen go through agentctl's compact wrappers.
    ac="dart run ${AGENT_AGENTCTL_DIR:-$self_home}/bin/agentctl.dart"
    runner=flutter
    [[ "${AGENT_HOST_SDK:-flutter}" == dart ]] && runner=dart
    if grep -qE "${s}${runner}[[:space:]]+test\b" <<<"$cmd"; then
      deny "run tests with \`$ac t <test files>\`: it prints only the failures."
    fi
    if grep -qE "build_runner|${s}flutter[[:space:]]+gen-l10n|${s}just[[:space:]]+(codegen|l10n)\b|melos[[:space:]]+run[[:space:]]+(codegen|l10n)" <<<"$cmd"; then
      deny "generate with \`dart run ${AGENT_AGENTCTL_DIR:-$self_home}/bin/gen.dart <package>\`: one package, errors only. Codegen across the workspace rewrites other packages' generated files."
    fi
    if grep -qE "${s}just[[:space:]]+(test|lint|format)\b|${s}melos[[:space:]]+run[[:space:]]+(test|analyze)" <<<"$cmd"; then
      deny "the workspace suite takes minutes and the workflow runs it (W42); run your step's test files with \`$ac t\`."
    fi
    if grep -qE "\.agent/runs/" <<<"$cmd"; then
      deny "gate reports are long; the gate's JSON line names what fails — run that test file with \`$ac t\` to see why."
    fi
    # A file the brief holds in full is not read again (W72); pre_read.sh does the same for Read.
    list="${AGENT_INLINED_FILE:-}"
    if [[ -n "$list" && -f "$list" ]]; then
      while IFS= read -r seg; do
        w=(${=${seg//[\"\']/}})
        name="${w[1]:-}"
        files=(); sedn=0; script=0
        case "$name" in cat|head|tail|sed) ;; *) continue ;; esac
        for tok in ${w[2,-1]}; do
          if [[ "$tok" == -* ]]; then
            [[ "$name" == sed && "$tok" == -n ]] && sedn=1
          elif [[ "$name" == head || "$name" == tail ]] && [[ "$tok" =~ ^[+]?[0-9]+$ ]]; then
            continue
          elif [[ "$name" == sed && $script == 0 ]]; then
            script=1
          else
            files+=("$tok")
          fi
        done
        [[ "$name" == sed && $sedn == 0 ]] && continue
        (( ${#files[@]} == 1 )) || continue
        f="${files[1]}"
        [[ "$f" == /* || -z "${AGENT_WT:-}" ]] || f="$AGENT_WT/$f"
        f="${f:A}"
        listed "$f" && deny "$f is already in your brief, in full. Use it from there."
      done < <(sed -E 's/(\|\||&&|;|\|)/\n/g' <<<"$cmd")
    fi
    ;;
esac
exit 0
