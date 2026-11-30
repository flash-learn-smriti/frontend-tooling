---
tags:
  - spec-note
topic: agentctl_integration_test
kind: decision
id: D10
---
# D10 · -d and -x take a value in verify

The verify rule's value options gain `-d`/`--device-id` and `-x`/`--exclude-tags`, so `-x golden` no longer reads as a whole-package run. (user: no objection)
