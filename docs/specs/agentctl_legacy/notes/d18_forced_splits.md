---
tags:
  - spec-note
topic: agentctl_legacy
kind: decision
id: D18
---
# D18 · splits the import rules force

`StreamParser` and `StreamEvent` move up to `agents/domain` (chain presentation builds a parser); `chain_issue.dart` moves down to `feature/domain` (chain presentation uses `tracking`); `isGoldenImage`/`goldenImagesOf` leave `snap.dart` for `gates/domain/golden_images.dart` (the committer uses them); `ChainRun`'s exit codes get `chain/domain/exit_codes.dart` (`stack.dart` needs one); `runGh` joins `ghCommand` and `workflowLabels` gets `github/domain`. *(planner)*
