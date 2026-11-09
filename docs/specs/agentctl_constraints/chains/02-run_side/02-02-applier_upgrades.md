---
id: 02-02
title: "The applier sends upgrades in the one pub add and reports a conflict"
packages: [tool/agentctl]
tdd: strict
decisions: [D2, D3, D4, D9]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/run/deps_applier.dart
stubs: |
  // deps_applier.dart — not a tdd-stub: apply keeps its signature.
tests:
  - file: tool/agentctl/test/chain/presentation/run/deps_applier_test.dart
    cases:
      - "runs pub remove, then one pub add with the upgrade descriptors before the add descriptors (A4)"
      - "an upgrade of a dev dependency passes the dev: prefix so it stays one (A4)"
      - "an upgrade-only step runs only pub add (A4)"
      - "a version-solving failure puts the pubspecs back and returns the conflict report, never transient (A5)"
exemplar: tool/agentctl/test/chain/presentation/run/deps_applier_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/chain/presentation/run/deps_applier_test.dart"
forbid: ['\bprint\(', '''pub'',\s*''(upgrade|downgrade)''']
forbid_tests: ['Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): the deps phase applies upgrade:"
---
# 02-02 · Applier upgrades

Part of [[specs/agentctl_constraints/plan|plan]] · [[specs/agentctl_constraints/notes/deps_applier|DepsApplier]] · [[specs/agentctl_constraints/notes/upgrade_entry|upgrade entry]] · [[specs/agentctl_constraints/notes/conflict_report|conflict report]].

## Goal

`DepsApplier.apply` applies `upgrade:` in the package's one `pub add`, keeping each package's section, and a version-solving failure comes back as the conflict report (A4, A5).

## Do

- Build the add call's arguments as the upgrade descriptors, in `upgrade:` order, then the add descriptors. An upgrade descriptor is `dev:<name>:<constraint>` when the package's pubspec (read from `ws` before the calls) lists the name under `dev_dependencies`, else `<name>:<constraint>`. Run the add call when either list is non-empty.
- On a failing call, after putting the snapshot back: `solveConflict(ws, dir: dir, names: <the call's package names>, output: r.output)`; when non-null return `Failure.gate('$tool pub $verb failed in $dir: $conflict', isTransient: false)`, else today's failure unchanged. Update the doc comment of `apply` to name upgrades.
- Tests: the file's `Fixture` and `RecordingShell`, A4's pubspec written to `packages/demo/pubspec.yaml`. The failure case writes a root `pubspec.yaml` listing `packages/demo` and `packages/b` and a `packages/b/pubspec.yaml` with `path: ">=1.8.0 <1.9.2"`, answers the add with exit 65 and A5's `Because` line plus `HTTP 503`, and checks the message contains `- packages/b/pubspec.yaml: path >=1.8.0 <1.9.2`, `isTransient` is false and the pubspec and lock are back.

## Don't

- Don't run a separate `pub add` for upgrades, and never `pub upgrade` (D3).
- Don't change the halt or the `step-deps` summary: 02-03 and 02-04 do.
