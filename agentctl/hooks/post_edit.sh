#!/usr/bin/env bash
# PostToolUse hook (Edit|Write|MultiEdit) for orchestrator agents: analyze the edited file
# (inside the gate sandbox) and hand errors and warnings back, with its custom-rule
# violations (`ws lint --file`). It never rewrites the file —
# that forced a re-read after every edit (W53); polish formats and fixes. File length is
# smriti/file-length's. Nothing else runs here.
set -uo pipefail
path="$(jq -r '.tool_input.file_path // empty' 2>/dev/null)"
wt="${AGENT_WT:?}"
rel="${path#"$wt/"}"
say() { jq -n --arg m "$1" '{hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: $m}}'; }

[[ "$path" == *.dart && -f "$path" ]] || exit 0
tooling="${AGENT_TOOLING:?}"
case "$rel" in
  *.g.dart|*.freezed.dart|*.gr.dart|*.config.dart|*.mocks.dart|*.module.dart|*.pb*.dart|*/lib/l10n/*) exit 0 ;;
  packages/*/*|apps/*/*) ;;
  tool/agentctl/*) [[ "${AGENT_SELF_HOSTING:-}" == 1 ]] || exit 0 ;;
  *) exit 0 ;;
esac
pkg="$(cut -d/ -f1-2 <<<"$rel")"
cd "$wt" || exit 0
# A cold analyzer takes seconds per edit; the cache in the state dir keeps it warm. Only this
# hook binds it: gates run agent-written code, which could poison it.
cache="${AGENT_STATE_DIR:+$AGENT_STATE_DIR/analysis-cache}"
diags="$(AGENT_ANALYSIS_CACHE="$cache" "$tooling/run.sh" bash -c '
  cd "$2" || exit 0
  dart analyze --format=machine ${3:+"--cache=$3"} "${1#"$2"/}" 2>&1 | grep -E "^(ERROR|WARNING)\|" || true
' _ "$rel" "$pkg" "$cache" 2>/dev/null)"

# The custom rules (smriti/*): the same output .claude/hooks/lint_edited_file.sh gives humans.
# The sandbox kills a detached build when run.sh exits, so ws.sh compiles its AOT exe in line
# (seconds, once per ws_runner change in this worktree) and every later edit runs the exe.
custom="$("$tooling/run.sh" env WS_AOT_BUILD=sync tool/ws_runner/ws.sh lint --file "$rel" 2>/dev/null)"

msg=""
if [[ -n "$diags" ]]; then
  msg="Errors and warnings in $rel (lints are polish's job):"$'\n'
  msg+="$(awk -F'|' '{printf "- %s %s line %s: %s\n", tolower($1), tolower($3), $5, $8}' <<<"$diags" | head -20)"
fi
if [[ -n "$custom" ]]; then
  [[ -n "$msg" ]] && msg+=$'\n'
  msg+="$(head -21 <<<"$custom")"
fi
[[ -z "$msg" ]] && exit 0
say "$msg"
