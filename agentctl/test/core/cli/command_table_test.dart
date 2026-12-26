import 'dart:io';

import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/di/injection.dart';
import 'package:args/args.dart';
import 'package:get_it/get_it.dart';
import 'package:test/test.dart';

typedef _Row = ({Set<String> flags, Set<String> options});

const ({Set<String> flags, Set<String> options}) _kNone = (
  flags: <String>{},
  options: <String>{},
);

_Row _row({
  Set<String> flags = const <String>{},
  Set<String> options = const <String>{},
}) => (flags: flags, options: options);

final Map<String, _Row> _kRows = <String, _Row>{
  'red': _row(flags: <String>{'fix'}),
  'green': _row(options: <String>{'config'}),
  'precheck': _row(options: <String>{'config'}),
  'snap': _kNone,
  'polish': _row(flags: <String>{'verify', 'then-verify'}),
  'check': _row(options: <String>{'config'}),
  'chain-gate': _row(
    flags: <String>{'no-cache', 'skip-static'},
    options: <String>{'base'},
  ),
  'chain-lint': _row(options: <String>{'base'}),
  'chain-tests': _row(options: <String>{'base'}),
  'remote-tests': _kNone,
  'platform-builds': _kNone,
  'route-walk': _kNone,
  'quick': _row(
    options: <String>{'since', 'require-new-test', 'allow-removed'},
  ),
  'bench': _row(flags: <String>{'write-baseline'}, options: <String>{'runs'}),
  't': _kNone,
  'coverage': _kNone,
  'gen': _kNone,
  'deps': _kNone,
  'step-deps': _kNone,
  'docs-check': _kNone,
  'motion-check': _kNone,
  'plan-check': _kNone,
  'new-spec': _kNone,
  'progress': _kNone,
  'status': _kNone,
  'estimates': _kNone,
  'sandbox-settings': _kNone,
  'probe-context': _row(options: <String>{'role', 'model'}),
  'run-chain': _row(
    flags: <String>{'retry'},
    options: <String>{'override', 'reason'},
  ),
  'feature-run': _row(flags: <String>{'retry'}),
  'feature-start': _row(flags: <String>{'force', 'self-hosting'}),
  'publish-plan': _kNone,
  'rollback': _row(flags: <String>{'yes'}),
  'feature-finish': _row(flags: <String>{'yes'}),
  'restack': _kNone,
  'gh-sync': _kNone,
  'publish-milestone': _kNone,
  'migrate-notes': _row(flags: <String>{'force'}),
};

// lint-allow: smriti/test-mirror — the CLI command table across every registered command
void main() {
  late Map<String, AgentctlCommand> commands;

  setUpAll(() {
    final GetIt getIt = configureDependencies(GetIt.asNewInstance());
    commands = <String, AgentctlCommand>{
      for (final AgentctlCommand c in getIt.getAll<AgentctlCommand>())
        c.name: c,
    };
  });

  void expectOptions(List<String> names) {
    for (final String name in names) {
      final AgentctlCommand? command = commands[name];
      expect(command, isNotNull, reason: '$name is registered');
      final List<Option> options = command!.argParser.options.values
          .where((Option o) => o.name != 'help')
          .toList();
      final _Row row = _kRows[name]!;
      expect(
        options.where((Option o) => o.isFlag).map((Option o) => o.name).toSet(),
        row.flags,
        reason: '$name flags',
      );
      expect(
        options
            .where((Option o) => !o.isFlag)
            .map((Option o) => o.name)
            .toSet(),
        row.options,
        reason: '$name options',
      );
      expect(command.argParser.options.keys.toSet(), <String>{
        ...row.flags,
        ...row.options,
        'help',
      }, reason: '$name option names');
    }
  }

  test('the container registers exactly the 38 commands of the CLI', () {
    expect(commands.keys.toSet(), <String>{
      'red',
      'green',
      'snap',
      'polish',
      'check',
      'chain-gate',
      'chain-lint',
      'chain-tests',
      'remote-tests',
      'platform-builds',
      'route-walk',
      'quick',
      'bench',
      't',
      'coverage',
      'gen',
      'deps',
      'step-deps',
      'docs-check',
      'motion-check',
      'plan-check',
      'new-spec',
      'progress',
      'status',
      'estimates',
      'sandbox-settings',
      'probe-context',
      'run-chain',
      'feature-run',
      'feature-start',
      'publish-plan',
      'rollback',
      'feature-finish',
      'restack',
      'gh-sync',
      'publish-milestone',
      'migrate-notes',
      'precheck',
    });
    expect(commands, hasLength(38));
  });

  test('dev-env and env-check are gone: secrets come from secretspec at build '
      'time, not from env files', () {
    expect(commands.keys, isNot(contains('dev-env')));
    expect(commands.keys, isNot(contains('env-check')));
  });

  test('migrate-notes is registered and declares only --force (A8)', () {
    expectOptions(<String>['migrate-notes']);
  });

  test("the step gates declare today's flags and options (A5)", () {
    expectOptions(<String>[
      'red',
      'green',
      'snap',
      'polish',
      'check',
      'precheck',
    ]);
  });

  test("the remaining gates declare today's flags and options (A5)", () {
    expectOptions(<String>[
      'chain-gate',
      'chain-lint',
      'remote-tests',
      'platform-builds',
      'route-walk',
      'quick',
      'bench',
      't',
      'gen',
      'deps',
      'docs-check',
      'motion-check',
    ]);
  });

  test("the plan, reporting and agents commands declare today's flags and "
      'options (A5)', () {
    expectOptions(<String>[
      'plan-check',
      'new-spec',
      'progress',
      'status',
      'estimates',
      'sandbox-settings',
      'probe-context',
      'step-deps',
    ]);
  });

  test("the feature commands and run-chain declare today's flags and "
      'options (A5)', () {
    expectOptions(<String>[
      'run-chain',
      'feature-start',
      'publish-plan',
      'rollback',
      'feature-finish',
      'restack',
      'feature-run',
      'gh-sync',
      'publish-milestone',
    ]);
  });

  test('lib/agentctl.dart dispatches through the runner, with no switch over '
      'command names (A11)', () {
    final String source = File('lib/agentctl.dart').readAsStringSync();
    expect(source, contains('AgentctlRunner('));
    expect(source, isNot(matches(RegExp(r'\bswitch\s*\(\s*command\b'))));
    expect(source, isNot(contains("case 'run-chain'")));
  });
}
