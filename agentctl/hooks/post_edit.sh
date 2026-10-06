#!/usr/bin/env bash
# PostToolUse hook (Edit|Write|MultiEdit) for orchestrator agents: analyze the edited file
# (inside the gate sandbox) and hand errors and warnings back. It never rewrites the file —
# that forced a re-read after every edit (W53); polish formats and fixes. Warns when a lib
# file passes 500 lines. A package pubspec edit instead resolves dependencies: agents have
# no network (W59), so `agentctl deps` validates the pubspecs and runs pub get outside the
# sandbox. Nothing else runs here.
set -uo pipefail
path="$(jq -r '.tool_input.file_path // empty' 2>/dev/null)"
wt="${AGENT_WT:?}"
rel="${path#"$wt/"}"
say() { jq -n --arg m "$1" '{hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: $m}}'; }

self_pubspec=""
[[ "${AGENT_SELF_HOSTING:-}" == 1 ]] && self_pubspec="tool/agentctl/pubspec.yaml"
case "$rel" in
  packages/*/pubspec.yaml|apps/*/pubspec.yaml|packages/*/pubspec_overrides.yaml|apps/*/pubspec_overrides.yaml|"$self_pubspec")
    out="$(cd "$wt" && PATH="${AGENT_SDK:?}/bin:/usr/bin:/bin" "${AGENT_BIN:?}" deps 2>/dev/null)"
    say "$(jq -r '
      if .ok then "Dependencies resolved."
      elif .problems then (.problems | map("Dependency not allowed: \(.). Only pub.dev version constraints and workspace packages may be added.") | join("\n"))
      elif .tail then "flutter pub get failed:\n\(.tail)"
      else (.error // .summary // "agentctl deps printed nothing")
      end' <<<"$out" 2>/dev/null || echo "agentctl deps failed: $out")"
    exit 0
    ;;
esac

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
diags="$("$tooling/run.sh" bash -c '
  cd "$2" || exit 0
  dart analyze --format=machine "${1#"$2"/}" 2>&1 | grep -E "^(ERROR|WARNING)\|" || true
' _ "$rel" "$pkg" 2>/dev/null)"

msg=""
if [[ -n "$diags" ]]; then
  msg="Errors and warnings in $rel (lints are polish's job):"$'\n'
  msg+="$(awk -F'|' '{printf "- %s %s line %s: %s\n", tolower($1), tolower($3), $5, $8}' <<<"$diags" | head -20)"
fi
if [[ "$rel" == */lib/* ]]; then
  lines="$(wc -l < "$path")"
  if (( lines > 500 )); then
    msg+=$'\n'"Warning: $rel is $lines lines. Split it into part files (docs/guides/code_style.md)."
  fi
fi
[[ -z "$msg" ]] && exit 0
say "$msg"
