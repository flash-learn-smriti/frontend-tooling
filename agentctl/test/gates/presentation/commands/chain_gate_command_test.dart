import 'dart:convert';

import 'package:agentctl/src/core/provide.dart';
import 'package:agentctl/src/gates/data/archive_base_tests.dart';
import 'package:agentctl/src/gates/presentation/commands/chain_gate_command.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../_gate_workspace.dart';
import '../../../support/command_harness.dart';
import '../../../support/mocks.dart';

void main() {
  late CommandHarness harness;

  ChainGateCommand command(
    Provide<Workspace> ws,
    Provide<GitRepositoryInterface> git,
  ) => ChainGateCommand(
    workspaceOf: ws,
    gitOf: git,
    host: harness.host,
    baseTests: ArchiveBaseTests(),
  );

  setUp(() {
    harness = CommandHarness();
  });

  test("chain-gate without --base exits 2 with 'chain-gate: missing "
      "--base=<value>' (A18)", () async {
    expect(
      await harness.dispatch(
        command(harness.workspaceOf, provided(MockGitRepositoryInterface())),
        <String>['topic', '1'],
      ),
      2,
    );
    expect(harness.firstErrorLine, 'chain-gate: missing --base=<value>');
  });

  group('--skip-static', () {
    late GateWorkspace g;
    late String base;

    setUp(() async {
      g = await GateWorkspace.create();
      base = await g.git(<String>['rev-parse', 'HEAD']);
    });
    tearDown(() => g.dispose());

    Map<String, Object?> lastLine() =>
        jsonDecode(harness.out.toString().trim().split('\n').last)
            as Map<String, Object?>;

    test('chain-gate --skip-static runs no lint, format or docs and its checks '
        'have none of those keys', () async {
      final int code = await harness.dispatch(
        command(provided(g.ws), provided(gitFor(g.ws))),
        <String>['topic', '1', '--base=$base', '--skip-static'],
      );

      expect(code, 0, reason: harness.out.toString());
      expect(lastLine()['gate'], 'chain-gate');
      final Map<String, Object?> checks =
          lastLine()['checks']! as Map<String, Object?>;
      expect(checks.keys, isNot(contains('lint')));
      expect(checks.keys, isNot(contains('format')));
      expect(checks.keys, isNot(contains('docs')));
      expect(checks, containsPair('test', true));
      expect(
        g.shell.others.where(
          ((String, List<dynamic>) c) =>
              c.$1 == 'just' && c.$2.single == 'lint',
        ),
        isEmpty,
      );
    });

    test(
      'without --skip-static chain-gate still runs the static checks',
      () async {
        await harness.dispatch(
          command(provided(g.ws), provided(gitFor(g.ws))),
          <String>['topic', '1', '--base=$base'],
        );

        final Map<String, Object?> checks =
            lastLine()['checks']! as Map<String, Object?>;
        expect(checks, containsPair('lint', true));
        expect(checks, containsPair('format', true));
        expect(checks, containsPair('docs', true));
      },
    );
  });
}
