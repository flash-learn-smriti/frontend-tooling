---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A25
---
# A25 · an ignore inside a string

Given added lines such as `final s = '// ignore: x';`, `final s = "// ignore: x";` and `final s = r'// ignore: x';`, when polish looks for new ignore comments, then none of them is one. `f('a'); // ignore: x` and a plain `// ignore: x` line still are, and `// we ignore nothing` is not.

## Decisions

D26.
