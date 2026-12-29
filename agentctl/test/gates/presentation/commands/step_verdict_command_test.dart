import 'dart:convert';

import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/commands/step_verdict_command.dart';
import 'package:agentctl/src/workspace/data/io/io_host_environment.dart';
import 'package:agentctl/src/workspace/data/repositories/io_config_files.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/command_harness.dart';
import '../../../support/mocks.dart';

class _FakeVerdict extends StepVerdictCommand {
  _FakeVerdict({
    required super.workspaceOf,
    required super.gitOf,
    required super.configFiles,
    required super.host,
  });

  @override
  String get name => 'fake';

  @override
  String get description => 'fake verdict';

  bool called = false;
  String? seenConfig;
  bool? seenSelfHosting;

  @override
  Future<GateResult> verdict(
    StepContext ctx, {
    required String? configPath,
    required bool selfHosting,
  }) async {
    called = true;
    seenConfig = configPath;
    seenSelfHosting = selfHosting;
    return GateResult('fake', ok: true, summary: 'fake ok');
  }
}

void main() {
  late CommandHarness harness;
  late MockGitRepositoryInterface git;

  setUp(() {
    harness = CommandHarness();
    git = MockGitRepositoryInterface();
    harness.files
      ..write('/w/docs/specs/topic/requirements.md', '# requirements\n')
      ..write('/w/docs/specs/topic/plan.md', kPlan2)
      ..write(
        '/w/docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile2(
          fields: <String, String>{
            'tests': '',
            'stubs': '',
            'verify': '["true"]',
          },
        ),
      )
      ..write('/w/packages/demo/pubspec.yaml', 'name: demo\n');
  });

  _FakeVerdict command(HostEnvironment host) => _FakeVerdict(
    workspaceOf: harness.workspaceOf,
    gitOf: provided<GitRepositoryInterface>(git),
    configFiles: IoConfigFiles(harness.files),
    host: host,
  );

  test('selfHosting stays false without --config even when '
      'AGENT_SELF_HOSTING=1', () async {
    final _FakeVerdict cmd = command(
      const MapHostEnvironment(<String, String>{'AGENT_SELF_HOSTING': '1'}),
    );

    expect(await harness.dispatch(cmd, <String>['topic', '01-01']), 0);
    expect(cmd.called, isTrue);
    expect(cmd.seenSelfHosting, isFalse);
    expect(cmd.seenConfig, isNull);
  });

  test('selfHosting is true with --config and AGENT_SELF_HOSTING=1', () async {
    final _FakeVerdict cmd = command(
      const MapHostEnvironment(<String, String>{'AGENT_SELF_HOSTING': '1'}),
    );

    expect(
      await harness.dispatch(cmd, <String>[
        'topic',
        '01-01',
        '--config=tool/agentctl/config.yaml',
      ]),
      0,
    );
    expect(cmd.seenSelfHosting, isTrue);
    expect(cmd.seenConfig, 'tool/agentctl/config.yaml');
  });

  test('missing topic exits 2 naming <topic>', () async {
    final _FakeVerdict cmd = command(
      const MapHostEnvironment(<String, String>{}),
    );

    expect(await harness.dispatch(cmd, <String>[]), 2);
    expect(harness.firstErrorLine, 'fake: missing <topic>');
    expect(cmd.called, isFalse);
  });

  test('missing step exits 2 naming <step>', () async {
    final _FakeVerdict cmd = command(
      const MapHostEnvironment(<String, String>{}),
    );

    expect(await harness.dispatch(cmd, <String>['topic']), 2);
    expect(harness.firstErrorLine, 'fake: missing <step>');
    expect(cmd.called, isFalse);
  });

  test('report is named <step>-<command name>', () async {
    final _FakeVerdict cmd = command(
      const MapHostEnvironment(<String, String>{}),
    );

    expect(await harness.dispatch(cmd, <String>['topic', '01-01']), 0);
    final Map<String, Object?> json =
        jsonDecode(harness.out.toString().trim()) as Map<String, Object?>;
    expect(json['report'], contains('01-01-fake'));
  });
}
