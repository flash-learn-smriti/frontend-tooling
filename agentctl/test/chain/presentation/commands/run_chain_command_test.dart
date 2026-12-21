import 'package:agentctl/src/chain/presentation/commands/run_chain_command.dart';
import 'package:get_it/get_it.dart';
import 'package:test/test.dart';

import '../../../support/command_harness.dart';

void main() {
  late CommandHarness harness;

  setUp(() => harness = CommandHarness());
  tearDown(GetIt.instance.reset);

  test(
    'run-chain topic x exits 2 with \'"x" is not a chain number\' (A18)',
    () async {
      expect(
        await harness.dispatch(RunChainCommand(), <String>['topic', 'x']),
        2,
      );
      expect(harness.firstErrorLine, '"x" is not a chain number');
    },
  );

  test('run-chain with --override and no --reason exits 2 with '
      "'run-chain: missing --reason=<value>' (A18)", () async {
    expect(
      await harness.dispatch(RunChainCommand(), <String>[
        'topic',
        '1',
        '--override=01-01/gate',
      ]),
      2,
    );
    expect(harness.firstErrorLine, 'run-chain: missing --reason=<value>');
  });

  test("run-chain without a chain exits 2 with 'run-chain: missing <chain>' "
      '(A18)', () async {
    expect(await harness.dispatch(RunChainCommand(), <String>['topic']), 2);
    expect(harness.firstErrorLine, 'run-chain: missing <chain>');
  });
}
