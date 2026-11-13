---
tags:
  - spec-note
topic: agentctl_legacy
kind: decision
id: D17
---
# D17 · before chain 01

`test/guide_docs_test.dart` failed on `dev` (`docs/lessons/test-writer.md` held 37 lessons, cap 24), and the coverage command reports no percentage while a test fails. Done before chain 01: the lessons file was merged to 22 entries on `dev`, `dev` merged into `feat-agentctl_legacy`, and `coverage_floor` is 89.9 (9734 of 10820 lines, `lineCoverageOf`). It was measured with `dart test -j 4`, because at the default concurrency `just agentctl-coverage` timed out 6 to 13 e2e and codegen cases, which pass serially. A chain gate that halts on such a timeout is re-run, not answered with a test change. *(planner)*
