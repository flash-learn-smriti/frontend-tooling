---
tags:
  - spec-note
topic: edit_agentctl
kind: behaviour
id: A27
---
# A27 · Given a tdd: refactor step

Given a `tdd: refactor` step, when a test file it modified, or one importing a lib file it modified or deleted, has a failing case, then check fails naming it and the fixer runs; test files of the package that neither changed nor import a changed lib file are not run.
