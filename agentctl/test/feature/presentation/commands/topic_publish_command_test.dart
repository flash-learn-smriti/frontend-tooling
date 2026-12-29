import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/provide.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/local_env.dart';
import 'package:agentctl/src/feature/presentation/commands/topic_publish_command.dart';
import 'package:agentctl/src/github/domain/repositories/board_for.dart';
import 'package:agentctl/src/github/domain/repositories/board_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/host_tools.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/trusted_root.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/command_harness.dart';
import '../../../support/fake_clock.dart';
import '../../../support/mocks.dart';
import '../../../support/recording_shell.dart';

class _FakePublish extends TopicPublishCommand {
  _FakePublish({
    required super.workspaceOf,
    required super.configOf,
    required super.gitHubOf,
    required super.boardForOf,
    required super.trustedRootOf,
    required super.repoForOf,
    required super.clock,
  });

  @override
  String get name => 'fake-publish';

  @override
  String get description => 'fake publish';

  bool called = false;
  String? seenTopic;
  BoardRepositoryInterface? seenBoard;

  @override
  Future<GateResult> publish(Workspace ws, AgentctlConfig? config) async {
    seenTopic = arg(0, 'topic');
    called = true;
    seenBoard = boardFor(config);
    return GateResult('fake-publish', ok: true, summary: 'fake ok');
  }
}

void main() {
  late CommandHarness harness;
  late RecordingShell shell;
  late MockConfigRepositoryInterface config;

  setUp(() {
    harness = CommandHarness();
    shell = RecordingShell();
    for (final String tool in <String>['zsh', ...requiredTools()]) {
      harness.files.write('/usr/bin/$tool', '');
    }
    config = MockConfigRepositoryInterface();
    when(() => config.board())
        .thenReturn(const Right<Failure, AgentctlConfig?>(null));
  });

  _FakePublish command({Provide<ConfigRepositoryInterface>? configOf}) =>
      _FakePublish(
        workspaceOf: provided<Workspace>(
          Workspace('/w', shell, files: harness.files),
        ),
        configOf: configOf ?? provided<ConfigRepositoryInterface>(config),
        gitHubOf: notProvided<MockGitHubRepositoryInterface>(),
        boardForOf: BoardForProvider(notProvided<BoardFor>().call),
        trustedRootOf: notProvided<TrustedRoot>(),
        repoForOf: RepoForProvider(notProvided<RepoFor>().call),
        clock: FakeClock(),
      );

  test('requireTools runs before the config is read', () async {
    shell.on(
      (String exe, List<String> args) => exe == 'zsh',
      const ProcResult(1, '', ''),
    );
    final _FakePublish cmd = _FakePublish(
      workspaceOf: provided<Workspace>(
        Workspace('/w', shell, files: harness.files),
      ),
      configOf: notProvided<ConfigRepositoryInterface>(),
      gitHubOf: notProvided<MockGitHubRepositoryInterface>(),
      boardForOf: BoardForProvider(notProvided<BoardFor>().call),
      trustedRootOf: notProvided<TrustedRoot>(),
      repoForOf: RepoForProvider(notProvided<RepoFor>().call),
      clock: FakeClock(),
    );

    expect(await harness.dispatch(cmd, <String>['topic']), 2);
    expect(harness.firstErrorLine, contains('missing tools'));
    expect(cmd.called, isFalse);
  });

  test(
    'a config with no board gives a null board and never looks one up',
    () async {
      final _FakePublish cmd = command();

      expect(await harness.dispatch(cmd, <String>['topic']), 0);
      expect(cmd.called, isTrue);
      expect(cmd.seenTopic, 'topic');
      expect(cmd.seenBoard, isNull);
    },
  );

  test('a config error is reported before a missing topic', () async {
    when(() => config.board()).thenReturn(
      const Left<Failure, AgentctlConfig?>(
        Failure.gate('config.yaml: bad board'),
      ),
    );
    final _FakePublish cmd = command();

    expect(await harness.dispatch(cmd, <String>[]), 2);
    expect(harness.firstErrorLine, 'config.yaml: bad board');
    expect(cmd.called, isFalse);
  });

  test('missing topic exits 2 naming <topic>', () async {
    final _FakePublish cmd = command();

    expect(await harness.dispatch(cmd, <String>[]), 2);
    expect(harness.firstErrorLine, 'fake-publish: missing <topic>');
    expect(cmd.called, isFalse);
  });
}
