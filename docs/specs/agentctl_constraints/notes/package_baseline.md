---
tags:
  - spec-note
topic: agentctl_constraints
kind: entity
---
# PackageBaseline

What `plan-check` measures a package's planned versions and dependencies from: its pubspec at the merge-base with `origin/dev`.

Where it lives: `tool/agentctl/lib/src/plan/domain/entities/package_baseline.dart` (freezed), `fromPubspec`; built by `packageBaselines` in `package_baselines.dart`.

## Facts

- Today: `version`, `deps` and `devDeps` (name sets), `flutter`.
- New field `@Default({}) Map<String, String> constraints`: name → constraint text, as written, for every `dependencies` and `dev_dependencies` entry whose value is a YAML string. Sdk, path, git, hosted-map and bare (null, workspace) entries are left out.

## Decisions

D6, D7.
