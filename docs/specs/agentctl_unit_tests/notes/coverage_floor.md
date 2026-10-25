---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: rule
---
# coverage floor

The [[specs/agentctl_unit_tests/notes/line_coverage|line coverage]] of `tool/agentctl/lib` a
self-hosted feature may not fall below. It is recorded once, at the feature's start, in the
spec, and the chain gate holds every chain of that feature to it.

Where it lives: `coverage_floor:` in `docs/specs/<topic>/requirements.md`'s frontmatter; read by
`frontmatterNumber` (`tool/agentctl/lib/src/spec.dart`, 01-03) in `ChainGateCommand`; judged in
`workspaceGate` (`tool/agentctl/lib/src/gates/presentation/workspace_gate.dart`, 01-04); written
by `featureStart` (01-06).

## Facts

- The value is the measured percent rounded down to one decimal, written bare:
  `coverage_floor: 88.7`. This feature's is 88.7 (88.78 % on 0.80.0, measured while planning).
- The gate passes while `LineCoverage.meets(floor)` — at most 0.5 points below (D7).
- Only when the chain changed `tool/agentctl` does the gate run the agentctl suite, now always
  with `--coverage-path=coverage/lcov.info`; its coverage is then reported, and judged when a
  floor exists. Check name `agentctl_coverage`; data key `agentctl_coverage`:
  `88.3% (8901/10026 lines)` plus `, floor 88.7%` when there is a floor. Green summary suffix:
  `, agentctl coverage 88.3%` plus ` (floor 88.7%)` when there is one.
- A red suite is judged on its failing tests only; `agentctl_coverage` is not added then.
- A cached agentctl pass stores its lcov with `GateCache.storeLcov`, as a package's does, and a
  hit reads it back; a hit with no stored lcov runs the suite again.
- Who writes it: `feature-start … --self-hosting` (A10). Agents can never write requirements.md,
  so a chain cannot lower its own floor. A spec without the key is never judged (A6).
- The trust rule: a feature's own chains run the orchestrator at the merge-base with `dev`, so
  this feature's chains are not judged by it; the human compares by hand (A11).

## Decisions

D6, D7, D12, D13, D14, D17.
