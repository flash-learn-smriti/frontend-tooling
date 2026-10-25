---
id: 02-02
title: "just agentctl-coverage"
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D17]
read: []
verify:
  - "just agentctl-coverage"
commit: "build: just agentctl-coverage prints agentctl's line coverage"
---
# 02-02 · just agentctl-coverage

Part of [[specs/agentctl_unit_tests/plan|plan]] · a [[specs/agentctl_unit_tests/notes/human_chain|human chain]] step ·
[[specs/agentctl_unit_tests/notes/coverage_floor|coverage floor]].

## Goal

One command a human runs on each chain PR of this feature to compare the coverage with the floor
(A11).

## Do

- `justfile`, beside `agentctl-test`:

  ```
  # line coverage of tool/agentctl/lib (hand-written lines); compare with the spec's coverage_floor
  agentctl-coverage:
      dart run tool/agentctl/bin/agentctl.dart coverage tool/agentctl
  ```

- Run it on this branch: it prints the `coverage` result JSON whose summary reads
  `tool/agentctl line coverage <p>% (<hit>/<executable> lines)`, at least 88.2 (A27's bound).
  Write the value into the chain PR's description.

## Don't

- Don't add it to `just test` or CI: it is a by-hand check until the next feature's gate holds it.
