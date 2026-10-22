---
tags:
  - spec-note
topic: agentctl_dep
kind: entity
---
# PackageBaseline

What `plan-check` measures a package's planned versions and dependencies from: its pubspec at
the merge-base with `origin/dev`.

Where it lives: `tool/agentctl/lib/src/plan/domain/entities/package_baseline.dart`, freezed
`PackageBaseline({required String version, required Set<String> deps, required Set<String> devDeps, required bool flutter})`,
built by `PackageBaseline.fromPubspec(text)` → `Either<Failure, PackageBaseline>`.

## Facts

- `version`: the pubspec's `version:` (`''` when absent). `deps`/`devDeps`: the key names of
  `dependencies`/`dev_dependencies` (a bare `core:` counts). `flutter`: some entry of either
  section is a map with `sdk: flutter` (the rule of `usesFlutter` in `lib/src/flutter_tests.dart`).
- Unparsable YAML or a non-map document: `Failure.parse('pubspec.yaml', reason)`.
- `packageBaselines(ws, plan)` (`lib/src/plan/domain/package_baselines.dart`, beside `plan_rules.dart`,
  which also reads through the legacy `Workspace`; `chain` and `feature` may import only
  `plan/domain`) reads every
  package a step names at `git merge-base HEAD origin/dev`, falling back to `HEAD` when that
  command fails; a package with no pubspec there (new in this feature) or an unparsable one is
  left out, and the rules skip what needs its baseline.
- Keys are the step's package names: `smriti` for `apps/smriti`, `tool/agentctl` as is
  (`ws.packageDir(name)` maps them).
- `planIssues` without `baselines:` reads the working tree's pubspecs instead (tests, and the
  fallback). `planIssuesAtBase(ws, plan, config:, budgets:)` (`plan_rules.dart`, async) is
  `planIssues` with `baselines: await packageBaselines(ws, plan)` for format 3 (plain
  `planIssues`, no git, for older plans); `planCheck`, `publishPlan` and preflight call it.

## Decisions

D4, D23.
