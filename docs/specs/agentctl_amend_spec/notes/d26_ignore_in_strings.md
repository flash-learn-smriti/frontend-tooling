---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: decision
id: D26
---
# D26 · ignore comments in strings

`isIgnoreComment` counts a match only when the text before it on the line ends in code, by the stub scan's own mask, so a `// ignore:` inside a string literal is none. It judges one line, as polish hands it lines: an ignore on a later line of a multi-line string still counts (`ponytail:`). (user)
