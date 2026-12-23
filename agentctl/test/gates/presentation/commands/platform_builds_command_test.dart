import 'dart:convert';

import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/gates/presentation/commands/platform_builds_command.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';
import 'package:get_it/get_it.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/command_harness.dart';
import '../../../support/host_profiles.dart';
import '../../../support/mocks.dart';
import '../../../support/platforms_fixture.dart';
import '../../../support/recording_shell.dart';

/// The timeout the shell got for the ssh call that ran [command] on [host].
Duration? timeoutOf(RecordingShell shell, String host, String command) {
  final int i = shell.calls.indexWhere(
    ((String, List<dynamic>) c) =>
        c.$1 == 'ssh' &&
        c.$2.contains(host) &&
        remoteCommandText(c.$2.last).contains(command),
  );
  expect(i, isNonNegative, reason: 'no ssh call ran "$command" on $host');
  return shell.timeouts[i];
}

void main() {
  late CommandHarness harness;
  late RecordingShell shell;
  late MockConfigRepositoryInterface config;

  setUp(() async {
    await GetIt.instance.reset();
    harness = CommandHarness();
    shell = RecordingShell();
    await GetIt.instance.unregister<Workspace>();
    GetIt.instance.registerSingleton<Workspace>(
      Workspace('/w', shell, files: MemoryFileStore()),
    );
    config = MockConfigRepositoryInterface();
    when(() => config.budgets()).thenReturn(
      const Right<Failure, Budgets>(
        Budgets(workspaceGateMinutes: 33, platformGateMinutes: 77),
      ),
    );
    GetIt.instance.registerSingleton<ConfigRepositoryInterface>(config);
  });
  tearDown(GetIt.instance.reset);

  Map<String, Object?> lastLine() =>
      jsonDecode(harness.out.toString().trim().split('\n').last)
          as Map<String, Object?>;

  test(
    'platform-builds with no platforms config is skipped and green',
    () async {
      useProfile(kFrontendProfile);

      final int code = await harness.dispatch(PlatformBuildsCommand(), <String>[
        'topic',
        '1',
      ]);

      expect(code, 0);
      expect(lastLine()['gate'], 'platform-builds');
      expect(lastLine()['ok'], isTrue);
      expect(lastLine()['summary'], contains('skipped: no platforms'));
      expect(shell.calls, isEmpty);
    },
  );

  test('platform-builds runs a local build through zsh in the worktree and a '
      'remote build on its host, and exits 0 when all pass', () async {
    useProfile(profileWithPlatforms());
    shell.on(
      (String e, List<String> a) =>
          e == 'ssh' && remoteCommandText(a.last).contains('symbolic-ref'),
      const ProcResult(0, 'main\n', ''),
    );

    final int code = await harness.dispatch(PlatformBuildsCommand(), <String>[
      'topic',
      '1',
    ]);

    expect(code, 0, reason: harness.out.toString());
    expect(
      shell.calls.where(
        ((String, List<dynamic>) c) =>
            c.$1 == 'zsh' && c.$2.last == 'just build-gate web',
      ),
      hasLength(1),
    );
    expect(
      shell.calls.where(
        ((String, List<dynamic>) c) =>
            c.$1 == 'ssh' &&
            c.$2.contains('win') &&
            remoteCommandText(c.$2.last).contains('just build-gate windows'),
      ),
      hasLength(1),
    );
    expect(lastLine()['checks'], <String, bool>{
      'build:web': true,
      'build:windows': true,
    });
  });

  test('a failing local build exits 1 and its check is false', () async {
    useProfile(profileWithPlatforms());
    shell
      ..on(
        (String e, List<String> a) =>
            e == 'ssh' && remoteCommandText(a.last).contains('symbolic-ref'),
        const ProcResult(0, 'main\n', ''),
      )
      ..on(
        (String e, List<String> a) =>
            e == 'zsh' && a.contains('just build-gate web'),
        const ProcResult(1, 'web build failed', ''),
      );

    final int code = await harness.dispatch(PlatformBuildsCommand(), <String>[
      'topic',
      '1',
    ]);

    expect(code, 1);
    expect(lastLine()['ok'], isFalse);
    expect(lastLine()['checks'], containsPair('build:web', false));
  });

  test('platform-builds reads its budget from platform_gate_minutes in '
      'config.yaml: the remote build gets all of it', () async {
    useProfile(profileWithPlatforms());
    shell.on(
      (String e, List<String> a) =>
          e == 'ssh' && remoteCommandText(a.last).contains('symbolic-ref'),
      const ProcResult(0, 'main\n', ''),
    );

    await harness.dispatch(PlatformBuildsCommand(), <String>['topic', '1']);

    expect(
      timeoutOf(shell, 'win', 'just build-gate windows'),
      const Duration(minutes: 77),
    );
  });

  test('platform-builds gives the local build at most the whole platform '
      'budget from config.yaml', () async {
    useProfile(profileWithPlatforms());
    shell.on(
      (String e, List<String> a) =>
          e == 'ssh' && remoteCommandText(a.last).contains('symbolic-ref'),
      const ProcResult(0, 'main\n', ''),
    );

    await harness.dispatch(PlatformBuildsCommand(), <String>['topic', '1']);

    final int i = shell.calls.indexWhere(
      ((String, List<dynamic>) c) =>
          c.$1 == 'zsh' && c.$2.contains('just build-gate web'),
    );
    expect(i, isNonNegative);
    expect(shell.timeouts[i], lessThanOrEqualTo(const Duration(minutes: 77)));
    expect(shell.timeouts[i], greaterThan(const Duration(minutes: 76)));
  });
}
