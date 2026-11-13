---
tags:
  - spec-note
topic: agentctl_legacy
kind: behaviour
id: A5
---
# A5 · an environment read is direct I/O

Given `lib/src/chain/domain/x.dart` holding `final h = Platform.environment['HOME'];` on line 1,
when `directIoIssues` runs, then it returns
`['lib/src/chain/domain/x.dart:1: direct io (Platform.environment)']`. Given the same line in
`lib/src/workspace/data/x.dart`, or only inside a `//` comment, it returns nothing.

## Decisions

D8, D9.
