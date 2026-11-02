---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A23
---
# A23 · a human commit resets the phase budget

Given `01-01/green` ran 1.4M tokens and halted as step too big, when a human commits a fix to 01-01 and the run resumes, then the phase budget and the overrun count of `01-01/green` start from zero: only runs whose ledger `ts` is after the human commit's committer time count. A row with no `ts` counts as older. A human commit of another step resets nothing, and with no human commit every run counts as today.

## Decisions

D24.
