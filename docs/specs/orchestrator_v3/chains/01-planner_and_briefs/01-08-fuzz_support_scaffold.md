---
id: 01-08
title: scaffold fuzz_support and unstage chains 05 and 06
goal: G2
packages: [tool/agentctl]
tdd: none
runner: human
workspace_red_ok: false
decisions: [D26, D31]
read: [packages/test_support/pubspec.yaml, packages/test_support/AGENTS.md, pubspec.yaml]
verify: ["just plan-check TOPIC=orchestrator_v3", "just docs-check", "cd packages/fuzz_support && flutter analyze"]
forbid: []
commit: "chore(fuzz_support): scaffold the property-testing package"
---
# 01-08 · Scaffold `fuzz_support`, unstage chains 05–06

Part of [[specs/orchestrator_v3/plan|plan]] · goal G2 · package described in [[specs/orchestrator_v3/notes/fuzz_support|fuzz_support]].

## Goal

The agent chains can run: the package they build on exists in the workspace, and their step files are where plan-check and `run-chain` see them.

## Do

- `packages/fuzz_support/pubspec.yaml`: `name: fuzz_support`, `version: 0.1.0`, `publish_to: none`, `resolution: workspace`, sdk as `test_support`; dependencies `flutter` (sdk), `flutter_test` (sdk), `kiri_check: ^1.3.1`; dev `flutter_lints: ^6.0.0`.
- `packages/fuzz_support/lib/fuzz_support.dart`: library doc comment + `export 'package:kiri_check/kiri_check.dart';` only (`fuzzProperty` arrives in 05-01).
- `packages/fuzz_support/analysis_options.yaml` like `test_support`'s; **no** `test/` directory yet (`just test` runs `flutter test` in every package with one, and an empty one fails).
- `packages/fuzz_support/CLAUDE.md` → symlink to `AGENTS.md`, like every package.
- `packages/fuzz_support/AGENTS.md` in the shape of `test_support`'s: always a dev dependency; fixed seed and run count, never change `fuzzSeed` to make a failure go away; database properties 50 runs; no re-export from `test_support`; bump `version:` on change.
- Root `pubspec.yaml` `workspace:` gains `packages/fuzz_support` (alphabetical among the infra packages); `flutter pub get` at the root; commit the updated `pubspec.lock`.
- `git mv docs/specs/orchestrator_v3/staged/05-fuzz_pure docs/specs/orchestrator_v3/chains/` and the same for `06-fuzz_data`; remove the empty `staged/`; drop the "staged" callout in plan.md and change the Chains table directories to `chains/…`.
- Run `just plan-check TOPIC=orchestrator_v3` — chains 05–06 must now pass it (characterize, `fuzz_support`, `read:` paths).
- After chain 01 merges into `feat-orchestrator_v3`: `git switch feat-orchestrator_v3 && git pull --ff-only`, then `just publish-plan TOPIC=orchestrator_v3` again to create the chain 05–06 sub-issues.

## Don't

- Don't write `fuzzProperty` here — it's 05-01's red/green.
- Don't add `fuzz_support` to any other package yet.
