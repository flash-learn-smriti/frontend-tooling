---
id: 09-01
title: "GateCall"
packages: [tool/agentctl]
tdd: strict
decisions: [D6, D10, D22, D24]
read: []
files:
  - tool/agentctl/lib/src/gates/domain/entities/gate_call.dart
stubs: |
  // lib/src/gates/domain/entities/gate_call.dart
  @Freezed(fromJson: false, toJson: false)
  sealed class GateCall with _$GateCall {
    const GateCall._();
    const factory GateCall.red(String topic, String step, {@Default(false) bool fix}) = RedCall;
    const factory GateCall.green(String topic, String step) = GreenCall;
    const factory GateCall.snap(String topic, String step) = SnapCall;
    const factory GateCall.polish(String topic, String step, {@Default(false) bool verify, @Default(false) bool thenVerify}) = PolishCall;
    const factory GateCall.check(String topic, String step, {String? config}) = CheckCall;
    const factory GateCall.chainGate(String topic, String tag, {required String base}) = ChainGateCall;
    const factory GateCall.bench(String topic) = BenchCall;
    const factory GateCall.quick(String topic, {required String since, String? requireNewTest, String? allowRemoved}) = QuickCall;
    const factory GateCall.tests(List<String> files) = TestsCall;
    /// The argv the gate binary is run with; its first element names the command.
    List<String> toArgs() => throw UnimplementedError('tdd-stub');
  }
tests:
  - file: tool/agentctl/test/gates/domain/entities/gate_call_test.dart
    cases:
      - "red, green and snap calls give today's argv, with --fix last for a red fix (A7)"
      - "polish calls end in --verify or --then-verify (A7)"
      - "a check call adds --config=<path> only when it has one (A7)"
      - "a chain-gate call gives the topic, the tag and --base=<sha> (A7)"
      - "a quick call gives --since then --require-new-test and --allow-removed only when given; bench and tests give their positionals (A7)"
      - "every call's argv parses through the runner to the command its first element names (A7)"
exemplar: tool/agentctl/test/gates/domain/entities/forbid_rule_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/gates/domain/entities/gate_call_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): GateCall, the chain's typed gate request"
---
# 09-01 · GateCall

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/gate_call|GateCall]] · [[specs/agentctl_commands/notes/agentctl_command|AgentctlCommand]] · [[specs/agentctl_commands/notes/agentctl_runner|AgentctlRunner]].

## Goal

The chain has one typed request per gate whose argv is exactly today's and parses to the right command (A7).

## Do

- `tool/agentctl/pubspec.yaml`: version `0.74.0` → `0.75.0` (this chain's only bump).
- `lib/src/gates/domain/entities/gate_call.dart` per the stubs; `toArgs()` builds each list of the gate call note with a `switch` over the union; commit the generated part (`dart run tool/agentctl/bin/gen.dart tool/agentctl`).
- Literal expectations: `GateCall.red('t', '01-02')` → `['red', 't', '01-02']`, with `fix: true` → `['red', 't', '01-02', '--fix']`; `GateCall.check('t', '01-02', config: '/b/config.yaml')` → `['check', 't', '01-02', '--config=/b/config.yaml']`; `GateCall.chainGate('t', '03', base: 'abc')` → `['chain-gate', 't', '03', '--base=abc']`; `GateCall.quick('t', since: 'h', requireNewTest: 'packages/x', allowRemoved: '/f')` → `['quick', 't', '--since=h', '--require-new-test=packages/x', '--allow-removed=/f']`; `GateCall.tests(['a_test.dart'])` → `['t', 'a_test.dart']`.
- Round trip: build `AgentctlRunner` from `configureDependencies(GetIt.asNewInstance()).getAll<AgentctlCommand>()`; for one call of each variant, `runner.parse(call.toArgs())` doesn't throw and its `command!.name` is `call.toArgs().first`.

## Don't

- Don't use a call site yet (09-02 … 09-04), and don't change `Gates`, `SandboxedGates` or `GateRunner` (D24).
- Don't add `--no-cache` to `chainGate`: `GateRunner._cacheFlag` appends it.
