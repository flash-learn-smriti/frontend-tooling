import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/cli/agentctl_runner.dart';
import 'package:agentctl/src/core/di/injection.dart';
import 'package:agentctl/src/gates/domain/entities/gate_call.dart';
import 'package:get_it/get_it.dart';
import 'package:test/test.dart';

void main() {
  test("red, green and snap calls give today's argv, with --fix last for a "
      'red fix (A7)', () {
    expect(const GateCall.red('t', '01-02').toArgs(), ['red', 't', '01-02']);
    expect(const GateCall.red('t', '01-02', fix: true).toArgs(), [
      'red',
      't',
      '01-02',
      '--fix',
    ]);
    expect(const GateCall.green('t', '01-02').toArgs(), [
      'green',
      't',
      '01-02',
    ]);
    expect(const GateCall.snap('t', '01-02').toArgs(), ['snap', 't', '01-02']);
  });

  test('polish calls end in --verify or --then-verify (A7)', () {
    expect(const GateCall.polish('t', '01-02').toArgs(), [
      'polish',
      't',
      '01-02',
    ]);
    expect(const GateCall.polish('t', '01-02', verify: true).toArgs(), [
      'polish',
      't',
      '01-02',
      '--verify',
    ]);
    expect(const GateCall.polish('t', '01-02', thenVerify: true).toArgs(), [
      'polish',
      't',
      '01-02',
      '--then-verify',
    ]);
  });

  test('a check call adds --config=<path> only when it has one (A7)', () {
    expect(const GateCall.check('t', '01-02').toArgs(), [
      'check',
      't',
      '01-02',
    ]);
    expect(
      const GateCall.check('t', '01-02', config: '/b/config.yaml').toArgs(),
      ['check', 't', '01-02', '--config=/b/config.yaml'],
    );
  });

  test('a chain-gate call gives the topic, the tag and --base=<sha> (A7)', () {
    expect(const GateCall.chainGate('t', '03', base: 'abc').toArgs(), [
      'chain-gate',
      't',
      '03',
      '--base=abc',
    ]);
  });

  test('a quick call gives --since then --require-new-test and '
      '--allow-removed only when given; bench and tests give their '
      'positionals (A7)', () {
    expect(const GateCall.quick('t', since: 'h').toArgs(), [
      'quick',
      't',
      '--since=h',
    ]);
    expect(
      const GateCall.quick(
        't',
        since: 'h',
        requireNewTest: 'packages/x',
        allowRemoved: '/f',
      ).toArgs(),
      [
        'quick',
        't',
        '--since=h',
        '--require-new-test=packages/x',
        '--allow-removed=/f',
      ],
    );
    expect(const GateCall.quick('t', since: 'h', allowRemoved: '/f').toArgs(), [
      'quick',
      't',
      '--since=h',
      '--allow-removed=/f',
    ]);
    expect(const GateCall.bench('t').toArgs(), ['bench', 't']);
    expect(const GateCall.tests(['a_test.dart']).toArgs(), [
      't',
      'a_test.dart',
    ]);
  });

  test("every call's argv parses through the runner to the command its first "
      'element names (A7)', () {
    final runner = AgentctlRunner(
      configureDependencies(GetIt.asNewInstance()).getAll<AgentctlCommand>(),
    );
    const calls = <GateCall>[
      GateCall.red('t', '01-02', fix: true),
      GateCall.green('t', '01-02'),
      GateCall.snap('t', '01-02'),
      GateCall.polish('t', '01-02', thenVerify: true),
      GateCall.check('t', '01-02', config: '/b/config.yaml'),
      GateCall.chainGate('t', '03', base: 'abc'),
      GateCall.bench('t'),
      GateCall.quick(
        't',
        since: 'h',
        requireNewTest: 'packages/x',
        allowRemoved: '/f',
      ),
      GateCall.tests(['a_test.dart']),
    ];
    for (final call in calls) {
      final args = call.toArgs();
      expect(
        runner.parse(args).command!.name,
        args.first,
        reason: args.join(' '),
      );
    }
  });
}
