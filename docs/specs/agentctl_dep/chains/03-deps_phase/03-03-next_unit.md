---
id: 03-03
title: "nextUnit names the deps unit first"
packages: [tool/agentctl]
tdd: strict
decisions: [D19]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/run/run_access.dart
tests:
  - file: tool/agentctl/test/chain/presentation/run/preflight_test.dart
    cases:
      - "preflight names 01-01/deps as the next unit of a step that declares version: (A5)"
      - "preflight names 01-01/red once the step's deps commit exists (A5)"
      - "preflight names 01-01/red for a step that declares neither (A4)"
passes_at_red:
  - "preflight names 01-01/red once the step's deps commit exists (A5)"
  - "preflight names 01-01/red for a step that declares neither (A4)"
exemplar: tool/agentctl/test/chain/presentation/phases/snap_phase_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/run/preflight_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): the next unit of a step with declarations is its deps"
---
# 03-03 · nextUnit

Part of [[specs/agentctl_dep/plan|plan]] · [[specs/agentctl_dep/notes/deps_phase|deps phase]].

## Goal

The run's notion of the next unit, which preflight logs and checks an interrupted phase against,
knows the deps phase (A4, A5).

## Do

- `run_access.dart`: in `nextUnit`, before the red check, return `'${s.id}/deps'` when
  `s.declaresDeps` and `!has('deps', step: s.id)`.
- Tests in `preflight_test.dart`, set up as 03-02's (format-3 plan, `RecordingShell` for pub,
  01-01 with `version: 0.2.0`), run `chainRun(…, log: log)` and look for the first line starting
  `  next: ` — `  next: 01-01/deps`; after an empty deps commit for 01-01 (03-02's resume setup)
  `  next: 01-01/red`; with the fixture's format-2 plan and steps unchanged, `  next: 01-01/red`.
- `tool/agentctl/pubspec.yaml`'s version must not change in this step.

## Don't

- Don't change any other branch of `nextUnit`.
