---
tags:
  - spec-note
topic: agentctl_commands
kind: entity
---
# GateCall

The chain's typed request for one gate run: the contract between the phases that ask for a
gate and the gate commands that parse it.

Where it lives: `lib/src/gates/domain/entities/gate_call.dart`, a freezed sealed union (09-01).

## Facts

- `toArgs()` is exactly today's argv:
  - `GateCall.red(topic, step, fix: true)` → `['red', topic, step, '--fix']`; without `fix`,
    no flag.
  - `GateCall.green(topic, step)` → `['green', topic, step]`; `GateCall.snap` likewise.
  - `GateCall.polish(topic, step, verify: true)` → `['polish', topic, step, '--verify']`;
    `thenVerify: true` → `[…, '--then-verify']`.
  - `GateCall.check(topic, step, config: path)` → `['check', topic, step, '--config=<path>']`;
    no flag when `config` is null.
  - `GateCall.chainGate(topic, tag, base: sha)` → `['chain-gate', topic, tag, '--base=<sha>']`
    (`GateRunner._cacheFlag` still appends `--no-cache`).
  - `GateCall.bench(topic)` → `['bench', topic]`.
  - `GateCall.quick(topic, since: h, requireNewTest: d, allowRemoved: f)` →
    `['quick', topic, '--since=<h>', '--require-new-test=<d>', '--allow-removed=<f>']`, each
    optional flag only when given.
  - `GateCall.tests(files)` → `['t', ...files]`.
- The sandbox boundary does not change: `Gates.run(List<String>)`, `SandboxedGates`,
  `GateRunner.runGate` and `Ladder.climb(gate:)` keep taking argv, and call sites pass
  `call.toArgs()`. Self-check strings stay `.join(' ')` of the same lists.

## Decisions

D6, D24
