---
id: 03-01
title: "isGoldenImage and goldenImagesOf into gates/domain"
packages: [tool/agentctl]
tdd: refactor
version: 0.90.3
decisions: [D18]
read: []
files:
  - tool/agentctl/lib/src/commands/snap.dart
  - tool/agentctl/lib/src/gates/domain/golden_images.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/check_gate_test.dart test/chain/presentation/phases/snap_phase_test.dart test/chain/presentation/run/committer_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): golden-image helpers into gates/domain"
---
# 03-01 · isGoldenImage and goldenImagesOf into gates/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

The committer and the check gate ask `gates/domain/golden_images.dart` which paths are golden images, so `snap.dart` can move into `gates/presentation` (D18).

## Do

- Move `isGoldenImage`, `goldenImagesOf`, `goldenEnvironments` (which `goldenImagesOf` uses) and the private regex they share from `lib/src/commands/snap.dart` into the new `lib/src/gates/domain/golden_images.dart`, bodies unchanged.
- `snap.dart` imports the new file (and uses `goldenEnvironments` from it); `chain/presentation/run/committer.dart` and `gates/presentation/check_gate.dart` import it instead of `snap.dart`, imports only.

## Don't

- Don't move the `snap` gate itself (its own step).
