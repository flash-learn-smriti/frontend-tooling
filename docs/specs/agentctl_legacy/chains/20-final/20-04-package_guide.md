---
id: 20-04
title: "The package guide's layout"
packages: [tool/agentctl]
tdd: refactor
decisions: [D20]
read: []
files:
  - tool/agentctl/AGENTS.md
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/guide_docs_test.dart"
forbid: ['\bprint\(']
commit: "docs(agentctl): the package guide's layout without legacy folders"
---
# 20-04 · The package guide's layout

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/host_environment|HostEnvironment]] · [[specs/agentctl_legacy/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`tool/agentctl/AGENTS.md` describes the tree as it now is (D20).

## Do

- **Layout**: delete the "Legacy, unjudged" bullet and the legacy-folder clause of the placement rule; `core/` lists `result.dart`, `infra_failure.dart`, `dart_source.dart`, `cli/`, `di/` (with `chain_run_root.dart`), `layout/`; state the core import rule (D5).
- Add two bullets: the environment only through `HostEnvironment`, git only through `GitRepositoryInterface`, adapters only from `data/`, `core/di/` and `lib/agentctl.dart`.
- Drop the sentence about `app_style_structure` reshaping the package and "Until a feature moves code, the legacy folders stay"; repoint every `lib/src/` path the file names to its new home (`Halt` is in `lib/src/workspace/domain/repo.dart`).

## Don't

- Don't add counts or `file:line` references.
