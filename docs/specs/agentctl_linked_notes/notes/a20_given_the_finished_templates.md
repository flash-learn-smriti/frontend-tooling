---
tags:
  - spec-note
topic: agentctl_linked_notes
kind: behaviour
id: A20
---
# A20 · Given the finished templates

Given the finished templates, when `just docs-check` runs, then it is green, and
`docs/_templates/spec_behaviour.md` and `spec_decision.md` each hold `tags: [spec-note]`,
`topic: {{topic}}`, their `kind:` and an `id:` placeholder.
