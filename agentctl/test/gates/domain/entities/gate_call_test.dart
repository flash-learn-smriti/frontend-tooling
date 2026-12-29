import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/cli/agentctl_runner.dart';
import 'package:agentctl/src/core/di/injection.dart';
import 'package:agentctl/src/gates/domain/entities/gate_call.dart';
import 'package:get_it/get_it.dart';
import 'package:test/test.dart';

void main() {
  test("red, green and snap calls give today's argv, with --fix last for a "
      'red fix (A7)', () {
    expect(const GateCall.red('t', '01-02').toArgs(), <String>[
      'red',
      't',
      '01-02',
    ]);
    expect(const GateCall.red('t', '01-02', fix: true).toArgs(), <String>[
      'red',
      't',
      '01-02',
      '--fix',
    ]);
    expect(const GateCall.green('t', '01-02').toArgs(), <String>[
      'green',
      't',
      '01-02',
    ]);
    expect(const GateCall.snap('t', '01-02').toArgs(), <String>[
      'snap',
      't',
      '01-02',
    ]);
  });

  test('polish calls end in --verify or --then-verify (A7)', () {
    expect(const GateCall.polish('t', '01-02').toArgs(), <String>[
      'polish',
      't',
      '01-02',
    ]);
    expect(const GateCall.polish('t', '01-02', verify: true).toArgs(), <String>[
      'polish',
      't',
      '01-02',
      '--verify',
    ]);
    expect(
      const GateCall.polish('t', '01-02', thenVerify: true).toArgs(),
      <String>['polish', 't', '01-02', '--then-verify'],
    );
  });

  test('a check call adds --config=<path> only when it has one (A7)', () {
    expect(const GateCall.check('t', '01-02').toArgs(), <String>[
      'check',
      't',
      '01-02',
    ]);
    expect(
      const GateCall.check('t', '01-02', config: '/b/config.yaml').toArgs(),
      <String>['check', 't', '01-02', '--config=/b/config.yaml'],
    );
  });

  test('a chain-gate call gives the topic, the tag and --base=<sha> (A7)', () {
    expect(const GateCall.chainGate('t', '03', base: 'abc').toArgs(), <String>[
      'chain-gate',
      't',
      '03',
      '--base=abc',
    ]);
  });

  test('a chain-lint call gives the topic, the tag and --base=<sha> (V3)', () {
    expect(const GateCall.chainLint('t', '03', base: 'abc').toArgs(), <String>[
      'chain-lint',
      't',
      '03',
      '--base=abc',
    ]);
  });

  test('a chain-tests call gives the topic, the tag and --base=<sha> (V3)', () {
    expect(const GateCall.chainTests('t', '03', base: 'abc').toArgs(), <String>[
      'chain-tests',
      't',
      '03',
      '--base=abc',
    ]);
  });

  test('a platform-builds call gives the topic and the tag (V3)', () {
    expect(const GateCall.platformBuilds('t', '03').toArgs(), <String>[
      'platform-builds',
      't',
      '03',
    ]);
  });

  test('a route-walk call gives the topic and the tag (V3)', () {
    expect(const GateCall.routeWalk('t', '03').toArgs(), <String>[
      'route-walk',
      't',
      '03',
    ]);
  });

  test('quick: --since, --require-new-test, --allow-removed when given; '
      'bench/tests positionals (A7)', () {
    expect(const GateCall.quick('t', since: 'h').toArgs(), <String>[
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
      <String>[
        'quick',
        't',
        '--since=h',
        '--require-new-test=packages/x',
        '--allow-removed=/f',
      ],
    );
    expect(
      const GateCall.quick('t', since: 'h', allowRemoved: '/f').toArgs(),
      <String>['quick', 't', '--since=h', '--allow-removed=/f'],
    );
    expect(const GateCall.bench('t').toArgs(), <String>['bench', 't']);
    expect(const GateCall.tests(<String>['a_test.dart']).toArgs(), <String>[
      't',
      'a_test.dart',
    ]);
  });

  test('a green call adds --config=<path> only when it has one', () {
    expect(
      const GateCall.green('t', '01-02', config: '/b/c.yaml').toArgs(),
      <String>['green', 't', '01-02', '--config=/b/c.yaml'],
    );
  });

  test('a polish call with both flags gives --verify then --then-verify', () {
    expect(
      const GateCall.polish(
        't',
        '01-02',
        verify: true,
        thenVerify: true,
      ).toArgs(),
      <String>['polish', 't', '01-02', '--verify', '--then-verify'],
    );
  });

  test('a quick call with only --require-new-test keeps its order', () {
    expect(
      const GateCall.quick(
        't',
        since: 'h',
        requireNewTest: 'packages/x',
      ).toArgs(),
      <String>['quick', 't', '--since=h', '--require-new-test=packages/x'],
    );
  });

  test('a tests call gives the files in order, and only t with none', () {
    expect(const GateCall.tests(<String>[]).toArgs(), <String>['t']);
    expect(
      const GateCall.tests(<String>['a_test.dart', 'b_test.dart']).toArgs(),
      <String>['t', 'a_test.dart', 'b_test.dart'],
    );
  });

  test("every call's argv parses through the runner to the command its first "
      'element names (A7)', () {
    final AgentctlRunner runner = AgentctlRunner(
      configureDependencies(GetIt.asNewInstance()).getAll<AgentctlCommand>(),
    );
    const List<GateCall> calls = <GateCall>[
      GateCall.red('t', '01-02', fix: true),
      GateCall.green('t', '01-02'),
      GateCall.snap('t', '01-02'),
      GateCall.polish('t', '01-02', thenVerify: true),
      GateCall.check('t', '01-02', config: '/b/config.yaml'),
      GateCall.chainGate('t', '03', base: 'abc'),
      GateCall.chainLint('t', '03', base: 'abc'),
      GateCall.chainTests('t', '03', base: 'abc'),
      GateCall.platformBuilds('t', '03'),
      GateCall.routeWalk('t', '03'),
      GateCall.bench('t'),
      GateCall.quick(
        't',
        since: 'h',
        requireNewTest: 'packages/x',
        allowRemoved: '/f',
      ),
      GateCall.tests(<String>['a_test.dart']),
    ];
    for (final GateCall call in calls) {
      final List<String> args = call.toArgs();
      expect(
        runner.parse(args).command!.name,
        args.first,
        reason: args.join(' '),
      );
    }
  });
}
