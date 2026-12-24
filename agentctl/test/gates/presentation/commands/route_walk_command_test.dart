import 'dart:convert';

import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/gates/presentation/commands/route_walk_command.dart';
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

  test('route-walk with no platforms config is skipped and green', () async {
    useProfile(kFrontendProfile);

    final int code = await harness.dispatch(RouteWalkCommand(), <String>[
      'topic',
      '1',
    ]);

    expect(code, 0);
    expect(lastLine()['gate'], 'route-walk');
    expect(lastLine()['ok'], isTrue);
    expect(lastLine()['summary'], contains('skipped: no platforms'));
    expect(shell.calls, isEmpty);
  });

  test('route-walk runs the walk on its host over ssh and reports '
      'route-walk:<host>', () async {
    useProfile(profileWithPlatforms());
    shell.on(
      (String e, List<String> a) =>
          e == 'ssh' && remoteCommandText(a.last).contains('symbolic-ref'),
      const ProcResult(0, 'main\n', ''),
    );

    final int code = await harness.dispatch(RouteWalkCommand(), <String>[
      'topic',
      '1',
    ]);

    expect(code, 0, reason: harness.out.toString());
    expect(
      shell.calls.where(
        ((String, List<dynamic>) c) =>
            c.$1 == 'ssh' &&
            c.$2.contains('win') &&
            remoteCommandText(c.$2.last).contains('just route-walk'),
      ),
      hasLength(1),
    );
    expect(lastLine()['checks'], <String, bool>{'route-walk:win': true});
  });

  test('route-walk reads its timeout from platform_gate_minutes in '
      'config.yaml, not from the defaults', () async {
    useProfile(profileWithPlatforms());
    shell.on(
      (String e, List<String> a) =>
          e == 'ssh' && remoteCommandText(a.last).contains('symbolic-ref'),
      const ProcResult(0, 'main\n', ''),
    );

    await harness.dispatch(RouteWalkCommand(), <String>['topic', '1']);

    expect(
      timeoutOf(shell, 'win', 'just route-walk'),
      const Duration(minutes: 77),
    );
  });
}
