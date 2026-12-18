import 'dart:io';

import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/chain/presentation/chain_run.dart';
import 'package:agentctl/src/gates/data/run_sh_launcher.dart';
import 'package:agentctl/src/gates/domain/agentctl_codegen.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/shell.dart' show ProcResult;
import 'package:agentctl/src/workspace/domain/trusted_root.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/chain_run_harness.dart'
    show FakeGates, chainFixture, chainRun, defaultAgent, result;
import '../../support/fake_github.dart';
import '../../support/fake_runner.dart';
import '../../support/function_clock.dart';
import '../../support/recording_shell.dart';

const String _kWithBuildRunner =
    'name: agentctl\nversion: 0.1.0\n'
    'dev_dependencies:\n  build_runner: ^2.4.0\n';
const String _kWithoutBuildRunner = 'name: agentctl\nversion: 0.1.0\n';

const String _kSource = 'tool/agentctl/lib/model.dart';
const String _kGenerated = 'tool/agentctl/lib/model.g.dart';

List<String> _codegenArgs(StatePaths paths) => <String>[
  paths.runSh,
  'dart',
  'run',
  'build_runner',
  'build',
  '-d',
];

bool _isCodegen(String exe, List<dynamic> args) =>
    exe == 'bash' && args.contains('build_runner');

void main() {
  group('wantsCodegen', () {
    late Directory dir;
    late Workspace ws;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('agentctl_codegen_');
      ws = Workspace(dir.path, RecordingShell(), files: const IoFileStore())
        ..write('tool/agentctl/pubspec.yaml', _kWithBuildRunner);
    });
    tearDown(() => dir.deleteSync(recursive: true));

    test('wants it for a pending agentctl path under the flag', () {
      expect(
        wantsCodegen(ws, <String>[
          'packages/demo/lib/demo.dart',
          _kSource,
        ], selfHosting: true),
        isTrue,
      );
    });

    test('does not want it without build_runner in the pubspec', () {
      ws.write('tool/agentctl/pubspec.yaml', _kWithoutBuildRunner);
      expect(wantsCodegen(ws, <String>[_kSource], selfHosting: true), isFalse);
    });

    test('does not want it when nothing pending is in agentctl', () {
      expect(
        wantsCodegen(ws, <String>[
          'packages/demo/lib/demo.dart',
          'tool/agentctl_trusted.sh',
        ], selfHosting: true),
        isFalse,
      );
    });

    test('does not want it without the flag', () {
      expect(wantsCodegen(ws, <String>[_kSource], selfHosting: false), isFalse);
    });

    test('does not want it without an agentctl pubspec', () {
      File(p.join(dir.path, 'tool/agentctl/pubspec.yaml')).deleteSync();
      expect(wantsCodegen(ws, <String>[_kSource], selfHosting: true), isFalse);
    });

    test('runs through the snapshot run.sh in tool/agentctl with the flag '
        'set (A17)', () async {
      final RecordingShell shell = RecordingShell();
      final StatePaths paths = StatePaths(
        p.join(dir.path, 'state'),
        files: const IoFileStore(),
      );

      final ProcResult r = await agentctlCodegen(
        Workspace(dir.path, shell, files: const IoFileStore()),
        RunShLauncher(shell, paths),
        <String, String>{'AGENT_SDK': '/sdk', 'AGENT_SELF_HOSTING': '1'},
      );

      expect(r.ok, isTrue);
      expect(shell.calls.single.$1, 'bash');
      expect(shell.calls.single.$2, _codegenArgs(paths));
      expect(shell.cwds.single, p.join(dir.path, 'tool/agentctl'));
      expect(shell.envs.single['AGENT_SELF_HOSTING'], '1');
      expect(shell.envs.single['AGENT_SDK'], '/sdk');
    });
  });

  group('in a chain run', () {
    late Fixture f;
    late Directory origin;
    late StatePaths paths;
    late RecordingShell shell;
    late String base;

    void agentctlStep() {
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile2(
          fields: <String, String>{
            'packages': '[tool/agentctl]',
            'read': '[tool/agentctl/pubspec.yaml]',
            'files': '[$_kSource]',
            'tests':
                '\n  - file: tool/agentctl/test/answer_test.dart'
                '\n    cases: ["answers 42"]',
            'verify': '["cd tool/agentctl && dart test test/answer_test.dart"]',
          },
        ),
      );
    }

    setUp(() async {
      (f, origin) = await chainFixture();
      paths = StatePaths(
        Directory.systemTemp.createTempSync('agentctl_state_').path,
        files: const IoFileStore(),
      );
      shell = RecordingShell(passThrough: (String exe, _) => exe == 'git');
      f.write('tool/agentctl/pubspec.yaml', _kWithBuildRunner);
      agentctlStep();
      f.write(
        'docs/specs/topic/requirements.md',
        f.ws
            .read('docs/specs/topic/requirements.md')
            .replaceFirst('status: Draft', 'status: Draft\nself_hosting: true'),
      );
      await f.git(<String>['add', '.']);
      await f.git(<String>['commit', '-q', '-m', 'agentctl pubspec']);
      await f.git(<String>['push', '-q', 'origin', 'feat-topic']);
      await f.git(<String>[
        'push',
        '-q',
        'origin',
        'feat-topic:refs/heads/dev',
      ]);
      await f.git(<String>['fetch', '-q', 'origin']);
      base = await f.git(<String>['rev-parse', 'origin/dev']);
    });
    tearDown(() {
      f.dispose();
      origin.deleteSync(recursive: true);
      Directory(paths.dir).deleteSync(recursive: true);
    });

    FakeRunner runner({bool touchAgentctl = true}) => FakeRunner((
      AgentSpec spec,
    ) {
      if (!touchAgentctl || spec.env['AGENT_STEP'] != '01-01') {
        return defaultAgent(f, spec);
      }
      switch (spec.role) {
        case 'test-writer':
          f.write('tool/agentctl/test/answer_test.dart', 'void main() {}\n');
        case 'implementer' || 'lint-fixer' || 'fixer':
          f.write(_kSource, 'class Model {}\n');
      }
      return result(spec, <String, Object?>{
        'status': 'done',
        'summary': '',
        'notes': '',
      });
    });

    ChainRun run(FakeRunner runner, {List<String>? log}) {
      final Workspace ws = Workspace(
        f.dir.path,
        shell,
        files: const IoFileStore(),
      );
      final GitRepository git = GitRepository(
        ws,
        InfraRetry(clock: FunctionClock(DateTime.now, (_) async {})),
      );
      final FunctionClock clock = FunctionClock(DateTime.now, (_) async {});
      return chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
        log: log,
        ws: ws,
        git: git,
        clock: clock,
        selfHosting: true,
        root: TrustedRoot(f.dir.path, base, files: const IoFileStore()),
      );
    }

    void generates() => shell.onCall(_isCodegen, (_) {
      f.write(_kGenerated, '// generated\n');
      return const ProcResult(0, '', '');
    });

    List<int> codegenCalls() => <int>[
      for (int i = 0; i < shell.calls.length; i++)
        if (_isCodegen(shell.calls[i].$1, shell.calls[i].$2)) i,
    ];

    Future<List<String>> commitsAdding(String path) async => (await f.git(
      <String>['log', '--diff-filter=A', '--format=%s', '--', path],
    )).split('\n');

    test('an agent phase that touches agentctl runs build_runner there before '
        'the commit (A16)', () async {
      generates();

      expect(await run(runner()).run(), 0);

      expect(codegenCalls(), isNotEmpty);
      expect(
        shell.cwds[codegenCalls().first],
        p.join(f.dir.path, 'tool/agentctl'),
      );
      expect(await f.git(<String>['status', '--porcelain']), isEmpty);
    });

    test('the generated files are staged in that phase commit (A16)', () async {
      generates();

      expect(await run(runner()).run(), 0);

      final List<String> generated = await commitsAdding(_kGenerated);
      expect(generated, hasLength(1));
      expect(
        await commitsAdding('tool/agentctl/test/answer_test.dart'),
        generated,
        reason: 'the phase that changed agentctl committed what it generated',
      );
    });

    test(
      'no codegen runs when the pubspec has no build_runner (A16)',
      () async {
        f.write('tool/agentctl/pubspec.yaml', _kWithoutBuildRunner);
        await f.git(<String>['commit', '-qam', 'drop build_runner']);
        await f.git(<String>['push', '-q', 'origin', 'feat-topic']);

        expect(await run(runner()).run(), 0);

        expect(codegenCalls(), isEmpty);
      },
    );

    test('no codegen runs when this phase changed nothing in agentctl '
        '(A16)', () async {
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile(id: '01-01'),
      );
      await f.git(<String>['commit', '-qam', 'step in demo']);
      await f.git(<String>['push', '-q', 'origin', 'feat-topic']);

      expect(await run(runner(touchAgentctl: false)).run(), 0);

      expect(codegenCalls(), isEmpty);
    });

    test('codegen runs through the snapshot run.sh with AGENT_SELF_HOSTING=1 '
        'and cwd tool/agentctl (A17)', () async {
      generates();

      expect(await run(runner()).run(), 0);

      final int i = codegenCalls().first;
      expect(shell.calls[i].$1, 'bash');
      expect(shell.calls[i].$2, _codegenArgs(paths));
      expect(shell.envs[i]['AGENT_SELF_HOSTING'], '1');
      expect(shell.envs[i]['AGENT_SDK'], '/sdk');
      expect(shell.cwds[i], p.join(f.dir.path, 'tool/agentctl'));
    });

    test('a failing codegen is logged and the phase continues to its '
        'gate', () async {
      shell.on(_isCodegen, const ProcResult(1, '', 'build_runner broke'));
      final List<String> log = <String>[];

      expect(await run(runner(), log: log).run(), 0);

      expect(
        log.where((String l) => l.contains('build_runner broke')),
        isNotEmpty,
      );
      expect(await commitsAdding(_kSource), contains(contains('green')));
    });
  });
}
