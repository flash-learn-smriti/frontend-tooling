---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: behaviour
id: A21
---
# A21 · Given a quality reviewer that reports

Given a quality reviewer that reports one finding the skeptic confirms, when the chain
runs, then the finding is posted, one fixer run fixes it in a `review-fix` commit, the chain gate
runs again, and the PR is ready.
