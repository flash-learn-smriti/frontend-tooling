---
tags:
  - spec-note
topic: agentctl_finish
kind: behaviour
id: A2
---
# A2 · Void entries migrate verbatim

Given the struck-through bullet `- ~~**A5** — Given no id, when called~~` with the continuation
line `  ~~once, stored~~`, when it migrates, then its note is `a5_given_no_id` and its body is
`~~Given no id, when called~~` and `~~once, stored~~` on two lines. Given the row
`| D1 | ~~Secret~~ | ~~text~~ |`, then its note is `d1_secret`, titled `Secret`, with the body
`~~text~~`.

## Decisions

D7, D8.
