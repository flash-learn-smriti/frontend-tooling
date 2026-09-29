#!/usr/bin/env bash
# PostToolUse hook (Edit|Write|MultiEdit) for orchestrator agents: dart format, dart fix and
# analyze the edited file (inside the gate sandbox) and hand the diagnostics back. Warns when
# a lib file passes 500 lines.
set -uo pipefail
path="$(jq -r '.tool_input.file_path // empty' 2>/dev/null)"
[[ "$path" == *.dart && -f "$path" ]] || exit 0
wt="${AGENT_WT:?}"
rel="${path#"$wt/"}"
case "$rel" in
  *.g.dart|*.freezed.dart|*.gr.dart|*.config.dart|*.mocks.dart|*.module.dart|*.pb*.dart|*/lib/l10n/*) exit 0 ;;
  packages/*/*|apps/*/*) ;;
  *) exit 0 ;;
esac
pkg="$(cut -d/ -f1-2 <<<"$rel")"
cd "$wt" || exit 0
diags="$("$wt/tool/agentctl/sandbox/run.sh" bash -c '
  dart format "$1" >/dev/null 2>&1
  cd "$2" || exit 0
  dart fix --apply "${1#"$2"/}" >/dev/null 2>&1
  dart format "${1#"$2"/}" >/dev/null 2>&1
  dart analyze --format=machine "${1#"$2"/}" 2>&1 | grep -E "^(ERROR|WARNING|INFO)\|" || true
' _ "$rel" "$pkg" 2>/dev/null)"

msg=""
if [[ -n "$diags" ]]; then
  msg="Diagnostics in $rel after dart format + dart fix (the file was rewritten; re-read before editing):"$'\n'
  msg+="$(awk -F'|' '{printf "- %s %s line %s: %s\n", tolower($1), tolower($3), $5, $8}' <<<"$diags" | head -20)"
fi
if [[ "$rel" == */lib/* ]]; then
  lines="$(wc -l < "$path")"
  if (( lines > 500 )); then
    msg+=$'\n'"Warning: $rel is $lines lines. Split it into part files (docs/guides/code_style.md)."
  fi
fi
[[ -z "$msg" ]] && exit 0
jq -n --arg m "$msg" '{hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: $m}}'
