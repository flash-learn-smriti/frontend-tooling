import 'dart:io';

import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/di/injection.dart';
import 'package:get_it/get_it.dart';
import 'package:test/test.dart';

/// Declared flags (`isFlag`) and options (value-taking) of one command.
typedef _Row = ({Set<String> flags, Set<String> options});

const _none = (flags: <String>{}, options: <String>{});

_Row _row({Set<String> flags = const {}, Set<String> options = const {}}) =>
    (flags: flags, options: options);

final _rows = <String, _Row>{
  'red': _row(flags: {'fix'}),
  'green': _none,
  'snap': _none,
  'polish': _row(flags: {'verify', 'then-verify'}),
  'check': _row(options: {'config'}),
  'chain-gate': _row(flags: {'no-cache'}, options: {'base'}),
  'quick': _row(options: {'since', 'require-new-test', 'allow-removed'}),
  'bench': _row(flags: {'write-baseline'}),
  't': _none,
  'coverage': _none,
  'gen': _none,
  'deps': _none,
  'step-deps': _none,
  'docs-check': _none,
  'motion-check': _none,
  'plan-check': _none,
  'new-spec': _none,
  'progress': _none,
  'status': _none,
  'estimates': _none,
  'sandbox-settings': _none,
  'probe-context': _row(options: {'role', 'model'}),
  'run-chain': _row(flags: {'retry'}, options: {'override', 'reason'}),
  'feature-run': _row(flags: {'retry'}),
  'feature-start': _row(flags: {'force', 'self-hosting'}),
  'publish-plan': _none,
  'rollback': _row(flags: {'yes'}),
  'feature-finish': _row(flags: {'yes'}),
  'restack': _none,
  'gh-sync': _none,
  'publish-milestone': _none,
  'env-check': _none,
  'dev-env': _none,
  'migrate-notes': _row(flags: {'force'}),
};

void main() {
  late Map<String, AgentctlCommand> commands;

  setUpAll(() {
    final getIt = configureDependencies(GetIt.asNewInstance());
    commands = {for (final c in getIt.getAll<AgentctlCommand>()) c.name: c};
  });

  void expectOptions(List<String> names) {
    for (final name in names) {
      final command = commands[name];
      expect(command, isNotNull, reason: '$name is registered');
      final options = command!.argParser.options.values
          .where((o) => o.name != 'help')
          .toList();
      final row = _rows[name]!;
      expect(
        options.where((o) => o.isFlag).map((o) => o.name).toSet(),
        row.flags,
        reason: '$name flags',
      );
      expect(
        options.where((o) => !o.isFlag).map((o) => o.name).toSet(),
        row.options,
        reason: '$name options',
      );
      expect(command.argParser.options.keys.toSet(), {
        ...row.flags,
        ...row.options,
        'help',
      }, reason: '$name option names');
    }
  }

  test('the container registers exactly the 34 commands of the CLI', () {
    expect(commands.keys.toSet(), _rows.keys.toSet());
    expect(commands, hasLength(34));
  });

  test('migrate-notes is registered and declares only --force (A8)', () {
    expectOptions(['migrate-notes']);
  });

  test("the step gates declare today's flags and options (A5)", () {
    expectOptions(['red', 'green', 'snap', 'polish', 'check']);
  });

  test('chain-gate, quick, bench, t, gen, deps, docs-check and motion-check '
      "declare today's flags and options (A5)", () {
    expectOptions([
      'chain-gate',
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
    expectOptions([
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
    expectOptions([
      'run-chain',
      'feature-start',
      'publish-plan',
      'rollback',
      'feature-finish',
      'restack',
      'feature-run',
      'gh-sync',
      'publish-milestone',
      'env-check',
      'dev-env',
    ]);
  });

  test('lib/agentctl.dart dispatches through the runner, with no switch over '
      'command names (A11)', () {
    final source = File('lib/agentctl.dart').readAsStringSync();
    expect(source, contains('AgentctlRunner('));
    expect(source, isNot(matches(RegExp(r'\bswitch\s*\(\s*command\b'))));
    expect(source, isNot(contains("case 'run-chain'")));
  });
}
