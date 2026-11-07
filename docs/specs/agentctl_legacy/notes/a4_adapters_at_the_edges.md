---
tags:
  - spec-note
topic: agentctl_legacy
kind: behaviour
id: A4
---
# A4 · system adapters are built at the edges

Given `lib/src/gates/domain/x.dart` holding `final f = IoFileStore();` on line 1, when
`constructionIssues` runs, then it returns `['lib/src/gates/domain/x.dart:1: constructs IoFileStore']`.
The same holds, one issue each, for `const SystemClock()`, `IoProcessControl(`, `IoLockStore(`,
`IoConfigFiles(` and `IoHostEnvironment(`.

Given the same lines in `lib/src/workspace/data/x.dart`, `lib/src/core/di/x.dart` or
`lib/agentctl.dart`, it returns nothing. Given `lib/src/orchestrator/entry.dart` holding
`final b = BoardRepository(a);` on line 1, it returns
`['lib/src/orchestrator/entry.dart:1: constructs BoardRepository']`: the file has no exemption.

## Decisions

D6, D9, D13.
