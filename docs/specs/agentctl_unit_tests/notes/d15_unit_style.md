---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: decision
id: D15
---
# D15 · Unit style

Solitary: the class under test is built directly, its collaborators are mocktail mocks of the concrete classes in `test/support/mocks.dart`, the I/O edges are the existing fakes and `MemoryFileStore`; shared setup in `test/support/run_unit.dart`. *(planner)*
