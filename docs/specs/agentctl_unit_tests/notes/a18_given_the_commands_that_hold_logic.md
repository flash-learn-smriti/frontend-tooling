---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: behaviour
id: A18
---
# A18 · Given the commands that hold logic

Given the commands that hold logic, when they are dispatched in-process with their
dependencies registered as fakes, then: `run-chain topic x` exits 2 with `"x" is not a chain
number`; `run-chain` with `--override` and no `--reason` exits 2 with
`run-chain: missing --reason=<value>`; `chain-gate` with no `--base` exits 2 with
`chain-gate: missing --base=<value>`; `progress topic x` exits 2; `publish-milestone` with no
board config exits 2 naming `tool/agentctl/config.yaml`; `dev-env` writes `.env.dev` from
`.env.example`, leaves an existing one alone and fails without an example; `estimates` uses
10 steps a day without a board config and the board's `steps_per_day` with one.
