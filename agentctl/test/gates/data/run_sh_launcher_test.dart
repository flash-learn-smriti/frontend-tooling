import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/di/injection.dart';
import 'package:agentctl/src/core/di/run_scope.dart';
import 'package:agentctl/src/gates/data/run_sh_launcher.dart';
import 'package:agentctl/src/gates/domain/sandbox_launcher.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:get_it/get_it.dart';
import 'package:test/test.dart';

import '../../support/recording_shell.dart';

void main() {
  late RecordingShell shell;
  late StatePaths paths;
  late RunShLauncher launcher;

  setUp(() {
    shell = RecordingShell();
    paths = StatePaths('/state/agentctl/t', files: const IoFileStore());
    launcher = RunShLauncher(shell, paths);
  });

  test(
    'runs zsh with run.sh and the command from the given cwd (A11)',
    () async {
      await launcher.run(
        <String>['flutter', '--version'],
        cwd: '/work/tree',
        env: const <String, String>{},
      );

      expect(shell.calls, hasLength(1));
      expect(shell.calls.single.$1, 'zsh');
      expect(shell.calls.single.$2, <String>[
        paths.runSh,
        'flutter',
        '--version',
      ]);
      expect(shell.cwds.single, '/work/tree');
    },
  );

  test('passes the env and the timeout through (A11)', () async {
    await launcher.run(
      <String>['dart', 'test'],
      cwd: '/w',
      env: const <String, String>{'CI': 'true'},
      timeout: const Duration(minutes: 3),
    );

    expect(shell.envs.single, <String, String>{'CI': 'true'});
    expect(shell.timeouts.single, const Duration(minutes: 3));
  });

  test('returns a non-zero exit code as data (A11)', () async {
    shell.on(
      (String e, List<String> a) => true,
      const ProcResult(1, 'out', 'err'),
    );

    final ProcResult r = await launcher.run(
      <String>['dart', 'analyze'],
      cwd: '/w',
      env: const <String, String>{},
    );

    expect(r.exitCode, 1);
    expect(r.stdout, 'out');
    expect(r.stderr, 'err');
  });

  test("returns the shell's 124 timeout result as it is (A11)", () async {
    shell.on(
      (String e, List<String> a) => true,
      const ProcResult(124, 'partial', ''),
    );

    final ProcResult r = await launcher.run(
      <String>['dart', 'test'],
      cwd: '/w',
      env: const <String, String>{},
      timeout: const Duration(seconds: 1),
    );

    expect(r.exitCode, 124);
    expect(r.timedOut, isTrue);
    expect(r.stdout, 'partial');
  });

  test('the container resolves SandboxLauncher to a RunShLauncher in a run '
      'scope with paths (A7)', () async {
    final GetIt getIt = configureDependencies(GetIt.asNewInstance());
    pushRunScope(
      getIt,
      ws: Workspace('/w', shell, files: const IoFileStore()),
      retry: () => InfraRetry(clock: const SystemClock()),
      paths: paths,
    );

    expect(
      getIt<SandboxLauncher>(),
      isA<RunShLauncher>().having(
        (RunShLauncher l) => l.paths,
        'paths',
        same(paths),
      ),
    );
    await getIt.popScope();
  });
}
