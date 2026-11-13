---
id: 01-04
title: "The chain gate reports and holds agentctl coverage"
packages: [tool/agentctl]
tdd: strict
decisions: [D7, D11, D13, D14, D24]
read: []
files:
  - tool/agentctl/lib/src/gates/presentation/workspace_gate.dart
  - tool/agentctl/lib/src/gates/presentation/commands/chain_gate_command.dart
stubs: |
  // not a tdd-stub: workspace_gate.dart gains a named parameter whose body keeps working
  Future<GateResult> workspaceGate(
    Workspace ws,
    GitRepositoryInterface git,
    String name,
    String base, {
    GateCache? cache,
    bool noCache = false,
    double? coverageFloor,
  });
tests:
  - file: tool/agentctl/test/workspace_gate_test.dart
    cases:
      - "the agentctl suite runs with --coverage-path and the green summary ends with its coverage and the floor (A5)"
      - "coverage at the floor minus 0.5 passes and below it fails agentctl_coverage, naming hit, executable and floor (A5)"
      - "without a floor the agentctl coverage is reported and never fails the gate (A6)"
      - "a cached agentctl pass reports the coverage it stored, and one without a stored lcov runs the suite again (A7)"
      - "a red agentctl suite is judged on its tests, with no agentctl_coverage check (A5)"
      - "a chain that did not change tool/agentctl reports no agentctl coverage (A7)"
passes_at_red:
  - "a red agentctl suite is judged on its tests, with no agentctl_coverage check (A5)"
  - "a chain that did not change tool/agentctl reports no agentctl coverage (A7)"
exemplar: tool/agentctl/test/plan/presentation/plan_check_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/workspace_gate_test.dart test/gate_cache_test.dart test/core/cli/command_table_test.dart"
forbid: ['\bprint\(', 'coverageThreshold\s*=\s*(?!90\b)']
commit: "feat(agentctl): the chain gate reports and holds tool/agentctl's line coverage"
---
# 01-04 · The floor in the chain gate

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/coverage_floor|coverage floor]] ·
[[specs/agentctl_unit_tests/notes/line_coverage|line coverage]].

## Goal

Whenever the chain gate runs the agentctl suite it measures the line coverage, reports it, and
fails a self-hosted feature's chain that fell more than 0.5 below its floor (A5–A7).

## Do

- `workspace_gate.dart`: `workspaceGate` takes `double? coverageFloor`. The agentctl branch
  (:102) deletes `tool/agentctl/coverage/lcov.info`, runs `runPackageTests(ws, agentctlDir,
  coverage: true)` after the analyze step of `_agentctlSuite`, reads the lcov and computes
  `lineCoverageOf(lcov, agentctlDir)`; a pass is cached as
  `CacheEntry(hash, coverage: true, lcov: cache.storeLcov(agentctlDir, lcov))`, and a cache hit
  counts only with `entry.coverage` and a non-null `cache.readLcov(entry)`, else the suite runs
  again — the same shape as the package loop above it. Correct the "about nine minutes" comment.
- Only for a passing suite with an lcov: data `agentctl_coverage` is
  `'<p>% (<hit>/<executable> lines)'` plus `', floor <f>%'` with a floor (one decimal each,
  `toStringAsFixed(1)`); with a floor, `checks['agentctl_coverage'] = cov.meets(floor)`. The green
  summary gains `', agentctl coverage <p>%'` plus `' (floor <f>%)'` with a floor. Texts as in the
  coverage floor note.
- `chain_gate_command.dart`: pass `coverageFloorOf(workspace, arg(0, 'topic'))` (01-03) as
  `coverageFloor`.
- Test-writer: `test/_gate_workspace.dart` `GateShell` also writes `lcov[dir]` for a `dart test`
  whose args hold `--coverage-path=<p>`, to `<dir>/<p>`. In the existing case "the chain gate runs
  analyze and the full dart test in tool/agentctl when the chain changed it (A21)" the expected
  args become `['test', '--reporter', 'json', '--coverage-path=coverage/lcov.info']`; nothing
  else there changes. New cases go in group `tool/agentctl`, with `tool/agentctl/lib/a.dart`
  written to touch it and an lcov of `SF:lib/a.dart` with 1000 `DA:` lines, the first N hit.
- Expected values: 883 hit, floor 88.7 → ok, summary ends `agentctl coverage 88.3% (floor 88.7%)`;
  882 → ok; 881 → not ok, summary `failed: agentctl_coverage`, data `agentctl_coverage`
  `88.1% (881/1000 lines), floor 88.7%`; 500, no floor → ok, summary ends `agentctl coverage 50.0%`.
  The cache case uses `GateCache(<temp dir>, '01', files: g.ws.files)` twice: the second gate runs
  no `dart test` and reports the same 88.3; with the stored lcov file deleted it runs it again.

## Don't

- Don't change the 90 % diff-coverage check, `diff_coverage.dart` or `pr_body.dart` (D14).
- Don't judge coverage when the suite is red or did not compile.
