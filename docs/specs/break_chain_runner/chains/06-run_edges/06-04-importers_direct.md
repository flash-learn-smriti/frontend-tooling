---
id: 06-04
title: "Title and review-state importers go direct"
packages: [tool/agentctl]
tdd: refactor
decisions: [D26]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/tracking.dart
  - tool/agentctl/lib/src/orchestrator/feature.dart
  - tool/agentctl/lib/src/orchestrator/pr_body.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/tracking_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): chain titles imported from the chain domain"
---
# 06-04 · Title and review-state importers go direct

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]].

## Goal

`tracking.dart`, `feature.dart` and `pr_body.dart` import the chain-title helpers and `ReviewState` from the chain domain, not from `run_chain.dart` (A2).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (this chain's first step bumped it).
- `tracking.dart` and `feature.dart`: replace `import 'run_chain.dart' show chainIssueTitle, featureIssueNumber, titleOfChain;` with `import '../chain/domain/chain_titles.dart';` (same `show`).
- `pr_body.dart`: replace `import 'run_chain.dart' show ReviewState, titleOfChain;` with imports of `../chain/domain/entities/review_state.dart` and `../chain/domain/chain_titles.dart`.

## Don't

- Don't change anything but import lines.
- Don't touch `stack.dart` (07-06).
