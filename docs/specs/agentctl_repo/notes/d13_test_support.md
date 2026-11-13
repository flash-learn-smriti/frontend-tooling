---
tags:
  - spec-note
topic: agentctl_repo
kind: decision
id: D13
---
# D13 · Test support

`test/support/`: the stateful fakes move there as `extends Fake implements …` with their recording API, plus `mocks.dart` with one `Mock` per new interface. (user)
