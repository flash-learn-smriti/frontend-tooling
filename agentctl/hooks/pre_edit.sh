#!/usr/bin/env bash
# PreToolUse hook (Edit|Write|MultiEdit|NotebookEdit) for orchestrator agents: phase-aware
# path guards. Exit 2 blocks the edit and sends the reason back.
#   test-writer  red: tests + lib stubs + dart_test.yaml · red-fix: tests only
#   implementer  never tests (dispute instead), except under tdd: refactor
#   lint-fixer, fixer  code and tests; their gates reject removed or weakened tests
set -uo pipefail
path="$(jq -r '.tool_input.file_path // .tool_input.notebook_path // empty' 2>/dev/null)"
[[ -z "$path" ]] && exit 0
wt="${AGENT_WT:?}"
role="${AGENT_ROLE:-}"
phase="${AGENT_PHASE:-}"
deny() { echo "Blocked for the $role ($phase): ${rel:-$path} — $1" >&2; exit 2; }

[[ "$path" == /* ]] || path="$wt/$path"
path="$(realpath -m "$path")"
[[ "$path" == "$wt/"* ]] || deny "outside the worktree"
rel="${path#"$wt/"}"

# Under self hosting tool/agentctl is editable; every other tool/ entry stays out of reach.
case "$rel" in
  pubspec.yaml|*/pubspec.yaml|pubspec_overrides.yaml|*/pubspec_overrides.yaml|pubspec.lock|*/pubspec.lock)
    deny "dependencies and versions are the plan's: the workflow applied this step's deps: and version:. If the work needs a dependency the step doesn't declare, end with test_dispute naming it" ;;
  docs/specs/*) deny "the plan is read-only; a wrong test or spec is a TEST_DISPUTE, not an edit" ;;
  analysis_options.yaml|*/analysis_options.yaml) deny "workflow tooling, docs and analyzer config are out of scope" ;;
  */env/.env*|.env*|*lib/src/config/env/env.g.dart) deny "env files are off limits" ;;
  */.dart_tool/*) deny "tool caches are off limits" ;;
  */test/goldens/*.png) deny "golden images are rendered by the snap phase; declare the golden test in the step's goldens: instead" ;;
  */benchmark/baseline.json) deny "benchmark baselines change only through a human's just bench-baseline" ;;
  tool/agentctl/*)
    [[ "${AGENT_SELF_HOSTING:-}" == 1 ]] || deny "workflow tooling, docs and analyzer config are out of scope" ;;
  tool/*|.claude/*|.github/*|docs/*|justfile|CLAUDE.md|AGENTS.md|melos.yaml)
    deny "workflow tooling, docs and analyzer config are out of scope" ;;
  packages/*|apps/*) ;;
  *) deny "only packages/ and apps/ are editable" ;;
esac

if [[ -n "${AGENT_PACKAGES:-}" ]]; then
  inside=0
  for d in $AGENT_PACKAGES; do [[ "$rel" == "$d/"* ]] && inside=1; done
  (( inside )) || deny "outside this step's packages ($AGENT_PACKAGES)"
fi

is_test=0
case "$rel" in */test/*|*/integration_test/*|*_test.dart) is_test=1 ;; esac
case "$role" in
  test-writer)
    if [[ "$phase" == "red" ]]; then
      case "$rel" in */test/*|*/integration_test/*|*/lib/*|packages/*/dart_test.yaml|apps/*/dart_test.yaml) ;; *) deny "the test-writer writes tests, lib stubs and dart_test.yaml only" ;; esac
    else
      (( is_test )) || deny "only test files in this phase"
    fi ;;
  implementer)
    (( is_test )) && [[ "${AGENT_TDD:-}" != refactor ]] && deny "tests are frozen. If a test is wrong, stop and end with a message starting TEST_DISPUTE: (file, case, why, the spec quote)" ;;
  lint-fixer|fixer) ;;
  *) deny "this role is read-only" ;;
esac
exit 0
