#!/usr/bin/env zsh
# PreToolUse hook (Edit|Write|MultiEdit|NotebookEdit) for orchestrator agents: phase-aware
# path guards. Exit 2 blocks the edit and sends the reason back.
#   test-writer  red: tests + lib stubs + dart_test.yaml · red-fix: tests only
#   implementer  never tests (dispute instead), except under tdd: refactor
#   lint-fixer, fixer  code and tests; their gates reject removed or weakened tests
set -uo pipefail
file_path="$(jq -r '.tool_input.file_path // .tool_input.notebook_path // empty' 2>/dev/null)"
[[ -z "$file_path" ]] && exit 0
wt="${AGENT_WT:?}"
role="${AGENT_ROLE:-}"
phase="${AGENT_PHASE:-}"
deny() { print -ru2 -- "Blocked for the $role ($phase): ${rel:-$file_path} — $1"; exit 2; }

[[ "$file_path" == /* ]] || file_path="$wt/$file_path"
file_path="${file_path:A}"
[[ "$file_path" == "$wt/"* ]] || deny "outside the worktree"
rel="${file_path#"$wt/"}"

# The host's layout comes from the orchestrator's environment (HostProfile): agentctl's own
# directory, the protected paths, the package roots and the specs directory. Under self hosting
# agentctl's directory is editable; every other protected entry stays out of reach.
spec_dir="${AGENT_SPECS_DIR:-docs/specs}"
own="${AGENT_AGENTCTL_DIR-}"
protected=(${=AGENT_PROTECTED:-tool .claude .github docs justfile CLAUDE.md AGENTS.md melos.yaml analysis_options.yaml pubspec.yaml})
roots=(${=AGENT_PACKAGE_ROOTS:-packages/ apps/})
out_of_scope="workflow tooling, docs and analyzer config are out of scope"
case "$rel" in
  pubspec.yaml|*/pubspec.yaml|pubspec_overrides.yaml|*/pubspec_overrides.yaml|pubspec.lock|*/pubspec.lock)
    deny "dependencies and versions are the plan's: the workflow applied this step's deps: and version:. If the work needs a dependency the step doesn't declare, end with test_dispute naming it" ;;
  analysis_options.yaml|*/analysis_options.yaml) deny "$out_of_scope" ;;
  */env/.env*|.env*|*lib/src/config/env/env.g.dart) deny "env files are off limits" ;;
  */.dart_tool/*) deny "tool caches are off limits" ;;
  */test/goldens/*.png) deny "golden images are rendered by the snap phase; declare the golden test in the step's goldens: instead" ;;
  */benchmark/baseline.json) deny "benchmark baselines change only through a human's just bench-baseline" ;;
esac
[[ "$rel" == "$spec_dir/"* ]] && deny "the plan is read-only; a wrong test or spec is a TEST_DISPUTE, not an edit"
editable=0
if [[ -n "$own" && "$own" != /* && "$rel" == "$own/"* ]]; then
  [[ "${AGENT_SELF_HOSTING:-}" == 1 ]] || deny "$out_of_scope"
  editable=1
fi
if (( ! editable )); then
  for entry in "${protected[@]}"; do
    [[ "$rel" == "$entry" || "$rel" == "$entry/"* ]] && deny "$out_of_scope"
  done
  for r in "${roots[@]}"; do
    [[ "$rel" == "$r"* ]] && editable=1
  done
  (( editable )) || deny "only ${roots[*]} are editable"
fi

if [[ -n "${AGENT_PACKAGES:-}" ]]; then
  inside=0
  for d in ${=AGENT_PACKAGES}; do [[ "$rel" == "$d/"* ]] && inside=1; done
  (( inside )) || deny "outside this step's packages ($AGENT_PACKAGES)"
fi

is_test=0
case "$rel" in */test/*|*/integration_test/*|*_test.dart) is_test=1 ;; esac
case "$role" in
  test-writer)
    if [[ "$phase" == "red" ]]; then
      case "$rel" in */test/*|*/integration_test/*|*/lib/*|*/dart_test.yaml) ;; *) deny "the test-writer writes tests, lib stubs and dart_test.yaml only" ;; esac
    else
      (( is_test )) || deny "only test files in this phase"
    fi ;;
  implementer)
    (( is_test )) && [[ "${AGENT_TDD:-}" != refactor ]] && deny "tests are frozen. If a test is wrong, stop and end with a message starting TEST_DISPUTE: (file, case, why, the spec quote)" ;;
  lint-fixer|fixer) ;;
  *) deny "this role is read-only" ;;
esac
exit 0
