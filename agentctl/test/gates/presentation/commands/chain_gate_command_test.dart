import 'package:agentctl/src/gates/presentation/commands/chain_gate_command.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:get_it/get_it.dart';
import 'package:test/test.dart';

import '../../../support/command_harness.dart';
import '../../../support/mocks.dart';

void main() {
  late CommandHarness harness;

  setUp(() {
    harness = CommandHarness();
    GetIt.instance.registerSingleton<GitRepositoryInterface>(
      MockGitRepositoryInterface(),
    );
  });
  tearDown(GetIt.instance.reset);

  test("chain-gate without --base exits 2 with 'chain-gate: missing "
      "--base=<value>' (A18)", () async {
    expect(
      await harness.dispatch(ChainGateCommand(), <String>['topic', '1']),
      2,
    );
    expect(harness.firstErrorLine, 'chain-gate: missing --base=<value>');
  });
}
