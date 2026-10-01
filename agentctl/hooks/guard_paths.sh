#!/usr/bin/env bash
# PreToolUse hook (Edit|Write|NotebookEdit) for workflow agents. Blocks edits a
# role may not make; exit 2 sends the reason back to the agent.
#
#   guard_paths.sh implementer   no test files, no docs/specs/
#   guard_paths.sh test-writer   only packages|apps/*/{test,lib}/ and pubspec.yaml
#   guard_paths.sh <other>       no docs/specs/
set -uo pipefail

role="${1:?role}"
input="$(cat)"
path="$(printf '%s' "$input" | jq -r '.tool_input.file_path // .tool_input.notebook_path // empty' 2>/dev/null)"
[[ -z "$path" ]] && exit 0

root="${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel 2>/dev/null)}"
rel="${path#"$root"/}"
rel="${rel//\\//}"

deny() {
  echo "Blocked for the $role: $rel — $1" >&2
  exit 2
}

case "$rel" in
  docs/specs/*) deny "the plan is read-only; report spec defects instead" ;;
  .claude/*|tool/agentctl/*) deny "workflow tooling is out of scope" ;;
esac

case "$role" in
  implementer)
    case "$rel" in
      */test/*|*_test.dart)
        deny "tests are frozen after the red commit. If a test is wrong, stop and return status test_dispute with your reasoning." ;;
    esac ;;
  test-writer)
    case "$rel" in
      packages/*/test/*|apps/*/test/*|packages/*/lib/*|apps/*/lib/*) ;;
      packages/*/pubspec.yaml|apps/*/pubspec.yaml) ;;
      *) deny "the test-writer only writes tests, lib stubs and pubspec.yaml" ;;
    esac ;;
esac
exit 0
