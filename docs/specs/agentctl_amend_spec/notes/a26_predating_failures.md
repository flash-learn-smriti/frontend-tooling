---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A26
---
# A26 · failures that predate the chain

Given the chain gate finds `packages/demo`'s test `a` of `test/a_test.dart` failing, when the same test, by name and by file below the package, also fails when run at the chain base, then it is listed under `failing_at_base` and not under `failing_packages`, and the `test` check passes when nothing else fails. A test that passes at base, one of the same name in another file, and a package whose base run did not compile fail the check as today. The base runs only the failing packages' failing test files, in an extract of the base removed afterwards, and only when something fails.

## Decisions

D27.
