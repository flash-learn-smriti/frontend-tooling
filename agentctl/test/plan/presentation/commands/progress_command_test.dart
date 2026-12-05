import 'package:agentctl/src/plan/presentation/commands/progress_command.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:get_it/get_it.dart';
import 'package:test/test.dart';

import '../../../support/command_harness.dart';
import '../../../support/fake_clock.dart';
import '../../../support/mocks.dart';

void main() {
  late CommandHarness harness;

  setUp(() {
    harness = CommandHarness();
    GetIt.instance
      ..registerSingleton<GitRepositoryInterface>(MockGitRepositoryInterface())
      ..registerSingleton<Clock>(FakeClock());
  });
  tearDown(GetIt.instance.reset);

  test(
    'progress topic x exits 2 with \'"x" is not a chain number\' (A18)',
    () async {
      expect(
        await harness.dispatch(ProgressCommand(), <String>[
          'topic',
          'x',
          'done',
        ]),
        2,
      );
      expect(harness.firstErrorLine, '"x" is not a chain number');
    },
  );
}
