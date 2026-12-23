import 'dart:convert';

import 'package:agentctl/src/gates/presentation/commands/platform_builds_command.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:get_it/get_it.dart';
import 'package:test/test.dart';

import '../../../support/command_harness.dart';
import '../../../support/host_profiles.dart';
import '../../../support/platforms_fixture.dart';
import '../../../support/recording_shell.dart';

void main() {
  late CommandHarness harness;
  late RecordingShell shell;

  setUp(() async {
    await GetIt.instance.reset();
    harness = CommandHarness();
    shell = RecordingShell();
    await GetIt.instance.unregister<Workspace>();
    GetIt.instance.registerSingleton<Workspace>(
      Workspace('/w', shell, files: MemoryFileStore()),
    );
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
}
