#!/usr/bin/env zsh
# PostToolUse hook (Edit|Write|MultiEdit) for interactive sessions: run `just quality`'s checks
# (`ws quality --fatal-warnings`) on the edited Dart file. Findings exit 2 on stderr.
# dead-code resolves the whole workspace (about 20s), so it alone runs under `deep`, which
# .claude/settings.json registers with asyncRewake; the default run is every other rule.
# ponytail: only findings in the edited file are reported, not those an edit causes elsewhere.
# ponytail: without flock, background runs of several edits overlap instead of being batched.
set -uo pipefail
[[ -n "${AGENT_WT:-}" ]] && exit 0
mode="${1:-fast}"
slow=dead-code

if ! command -v jq >/dev/null 2>&1; then
  print -u2 -r -- "quality hook could not run: jq is not on PATH"
  exit 1
fi

file="$(jq -r '.tool_input.file_path // empty' 2>/dev/null)"
[[ "$file" == *.dart && -f "$file" ]] || exit 0
file="${file:A}"
root="$(git -C "${file:h}" rev-parse --show-toplevel 2>/dev/null)" || exit 0
# A caller that pins WS_ROOT can also check the standalone tooling workspace.
[[ -f "$root/tooling.yaml" || "$root" == "${WS_ROOT:-}" ]] || exit 0
rel="${file#"${root:A}"/}"

[[ "/$rel" == */lib/* && "/$rel" != */.* ]] || exit 0
[[ "/${rel%%lib/*}" == */(build|test)/* ]] && exit 0
[[ "$rel" =~ '\.(g|freezed|gr|config|module|mocks?|steps|pb|pbenum|pbjson|pbgrpc|pbserver)\.dart$' ]] && exit 0
[[ "/$rel" =~ '/lib/l10n/[^/]+\.dart$' ]] && exit 0

unavailable() {
  jq -n --arg m "quality hook $1 for $rel: $(head -10 <<<"$2")" \
    '{systemMessage: $m, hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: $m}}'
  exit 0
}

err="$(mktemp)" || exit 0
trap 'rm -f "$err"' EXIT

tooling="$(zsh "${CLAUDE_PROJECT_DIR:-$root}/tool/tooling.sh" 2>"$err")" || unavailable "could not run" "$(<"$err")"
ws="$tooling/ws_runner/ws.sh"

if [[ $mode == deep ]]; then
  rules=$slow
else
  list="$("$ws" quality --list --root "$root" 2>"$err")" || unavailable "could not run" "$(<"$err")"
  rules="${(j:,:)${(@)${(f)list}:#$slow}}"
fi

files=("$rel")
if [[ $mode == deep ]] && command -v flock >/dev/null 2>&1; then
  state="$root/.dart_tool/ws_runner"
  mkdir -p "$state" && print -r -- "$rel" >>"$state/quality-hook.queue" && exec 9>"$state/quality-hook.lock" && flock 9
  mv "$state/quality-hook.queue" "$state/quality-hook.taken" 2>/dev/null || exit 0
  files=()
  for f in ${(u)${(f)"$(<"$state/quality-hook.taken")"}}; do
    [[ -f "$root/$f" ]] && files+=("$f")
  done
  rm -f "$state/quality-hook.taken"
  (( $#files )) || exit 0
  rel="${(j:, :)files}"
fi

scope=()
for f in $files; do scope+=(--file "$f"); done
out="$("$ws" quality --fatal-warnings --root "$root" --rules "$rules" $scope 2>"$err" 9>&-)"
rc=$?

findings=(${(f)out})
findings=(${findings:#*: missing evidence: *})
findings=(${findings:#<-> finding\(s\) ignored})

if (( (rc == 1 || rc == 2) && $#findings )); then
  {
    print -r -- "just quality findings in $rel:"
    print -rl -- ${findings[1,20]}
    (( $#findings > 20 )) && print -r -- "... and $(($#findings - 20)) more"
    (( rc == 2 )) && print -r -- "some rules did not complete: $(head -5 "$err")"
  } >&2
  exit 2
fi
(( rc == 0 )) && exit 0
(( rc == 2 )) && unavailable "did not complete" "$(<"$err")"
unavailable "failed (exit $rc)" "$(<"$err")"
