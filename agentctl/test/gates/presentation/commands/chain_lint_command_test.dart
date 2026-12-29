import 'dart:convert';

import 'package:agentctl/src/gates/presentation/commands/chain_lint_command.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../_gate_workspace.dart';
import '../../../support/command_harness.dart';

void main() {
  late CommandHarness harness;
  late GateWorkspace g;
  late String base;

  ChainLintCommand command() => ChainLintCommand(
    workspaceOf: provided(g.ws),
    gitOf: provided(gitFor(g.ws)),
  );

  setUp(() async {
    g = await GateWorkspace.create();
    base = await g.git(<String>['rev-parse', 'HEAD']);
    harness = CommandHarness();
  });
  tearDown(() => g.dispose());

  test("chain-lint without --base exits 2 with 'chain-lint: missing "
      "--base=<value>' (A18)", () async {
    expect(await harness.dispatch(command(), <String>['topic', '1']), 2);
    expect(harness.firstErrorLine, 'chain-lint: missing --base=<value>');
  });

  test('chain-lint runs the static checks and reports them as the chain-lint '
      'gate, green on a clean workspace', () async {
    final int code = await harness.dispatch(command(), <String>[
      'topic',
      '1',
      '--base=$base',
    ]);

    final Map<String, Object?> json = jsonDecode(
      harness.out.toString().trim().split('\n').last,
    ) as Map<String, Object?>;
    expect(code, 0, reason: harness.out.toString());
    expect(json['gate'], 'chain-lint');
    expect(json['ok'], isTrue);
    expect(json['checks'], <String, bool>{
      'lint': true,
      'format': true,
      'docs': true,
    });
  });
}
