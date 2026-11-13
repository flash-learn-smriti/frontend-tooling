---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: decision
id: D21
---
# D21 · Test files

Unit tests mirror `lib/src/` under `test/`. A class needing more than one step gets one file per step beside it: `<class>_<aspect>_test.dart`. Characterize steps may list several test files (6 cases in all), used to pack small classes. *(planner)*
