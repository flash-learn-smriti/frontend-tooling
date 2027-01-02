import 'package:agentctl/src/core/di/injection.dart';
import 'package:agentctl/src/core/di/run_scope.dart';
import 'package:agentctl/src/core/provide.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:get_it/get_it.dart';
import 'package:test/test.dart';

import '../../support/fake_clock.dart';
import '../../support/recording_shell.dart';

void main() {
  test('a provider taken before the run scope exists resolves inside it, '
      'and again in the next scope', () async {
    final GetIt getIt = configureDependencies(GetIt.asNewInstance());
    final Provide<Workspace> workspaceOf = getIt<Provide<Workspace>>();
    final Provide<GitRepositoryInterface> gitOf =
        getIt<Provide<GitRepositoryInterface>>();
    expect(workspaceOf.call, throwsStateError);

    for (final String root in <String>['/one', '/two']) {
      final Workspace ws = Workspace(
        root,
        RecordingShell(),
        files: MemoryFileStore(),
      );
      pushRunScope(
        getIt,
        ws: ws,
        retry: () => InfraRetry(clock: FakeClock()),
      );

      expect(identical(workspaceOf(), ws), isTrue);
      // lint-allow: smriti/vacuous-asserts — resolving from the pushed scope without a throw is the behaviour
      expect(gitOf(), isA<GitRepositoryInterface>());
      await getIt.popScope();
    }
  });
}
