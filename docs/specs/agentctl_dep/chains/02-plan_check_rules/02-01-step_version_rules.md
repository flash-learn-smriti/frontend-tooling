---
id: 02-01
title: "Each chain's first step sets the next version"
packages: [tool/agentctl]
tdd: strict
version: 0.77.0
decisions: [D3, D4, D17, D22, D23]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/version_rules.dart
stubs: |
  // lib/src/plan/domain/version_rules.dart
  /// Chain by chain, each package's first step sets `version:` one step above
  /// the one before ([baselines] first); no later step of the chain sets it.
  List<String> stepVersionIssues(
    Plan plan,
    Map<String, PackageBaseline> baselines,
  ) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/version_rules_test.dart
    cases:
      - "requires version: on a chain's first step that names a package (A13)"
      - "rejects version: on a later step of the same chain (A13)"
      - "rejects a malformed version, including one that drops the baseline's build number (A13, A14)"
      - "measures chain 01 from the baseline and chain 02 from chain 01 (A13)"
      - "requires the app's build number to grow by one (A14)"
      - "accepts a plan whose versions rise one step per chain (A13)"
exemplar: tool/agentctl/test/chain/domain/review_batches_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/plan/domain/version_rules_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): plan-check's step version rules"
---
# 02-01 · Step version rules

Part of [[specs/agentctl_dep/plan|plan]] · [[specs/agentctl_dep/notes/version_rules|version rules]] ·
[[specs/agentctl_dep/notes/package_baseline|PackageBaseline]].

## Goal

`stepVersionIssues` enforces one `version:` per package per chain, on its first step, exactly
one semver step above the previous chain's or the baseline (A13, A14).

## Do

- `tool/agentctl/pubspec.yaml`: version `0.76.0` → `0.77.0` (this chain's only bump).
- `lib/src/plan/domain/version_rules.dart`: `stepVersionIssues` of the stubs over
  `step.versions` (01-02) with `isVersion`/`isNextCore`/`isNextBuild` (01-04), walking
  `plan.chains` and their steps in order, emitting exactly the version rules note's messages,
  each prefixed `'${step.path}: '`.
- Tests build plans in memory:
  `Plan('topic', 'docs/specs/topic', [Chain(1, 'docs/specs/topic/chains/01-a', [Step.parse(path, text), …]), …], {}, [], format: 3)`,
  with step files `docs/specs/topic/chains/0C-a/0C-0S-a.md` whose frontmatter has `id`,
  `packages: [demo]` and the `version:` under test. Baselines:
  `{'demo': PackageBaseline(version: '0.1.0', deps: {}, devDeps: {}, flutter: true)}`, and
  `'smriti'` at `0.5.9+0` for the build cases.
- Values: chain 01 with no version on 01-01 (first message); 01-02 also setting one (second);
  `0.2` and, for `smriti`, `0.5.10` (third); chain 01 `0.2.0` then chain 02 `0.2.0` and `0.4.0`
  (fourth, naming `from 0.2.0`); `smriti` `0.5.10+0` (fifth); `0.2.0`, `0.3.0`, `1.0.0` over
  three chains and `smriti` `0.5.10+1` (no issue).
- `tool/agentctl/pubspec.yaml`'s version must not change again in this chain.

## Don't

- Don't read the Versions table here; 02-02 does.
- Don't report a package with no baseline and no earlier version for its value, only its form (D23).
