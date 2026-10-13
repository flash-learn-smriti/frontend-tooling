import 'dart:io';

import 'package:agentctl/src/gates/data/run_sh_launcher.dart';
import 'package:agentctl/src/orchestrator/agentctl_codegen.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:agentctl/src/orchestrator/retry.dart';
import 'package:agentctl/src/orchestrator/run_chain.dart';
import 'package:agentctl/src/orchestrator/trusted_root.dart';
import 'package:agentctl/src/shell.dart' show ProcResult;
import 'package:agentctl/src/workspace.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '_fixture.dart';
import 'run_chain_test.dart'
    show FakeGates, chainFixture, chainParts, defaultAgent, result;
import 'support/fake_github.dart';
import 'support/fake_runner.dart';
import 'support/function_clock.dart';
import 'support/recording_shell.dart';

const _withBuildRunner =
    'name: agentctl\nversion: 0.1.0\n'
    'dev_dependencies:\n  build_runner: ^2.4.0\n';
const _withoutBuildRunner = 'name: agentctl\nversion: 0.1.0\n';

const _source = 'tool/agentctl/lib/model.dart';
const _generated = 'tool/agentctl/lib/model.g.dart';

List<String> _codegenArgs(StatePaths paths) => [
  paths.runSh,
  'dart',
  'run',
  'build_runner',
  'build',
  '-d',
];

bool _isCodegen(String exe, List<String> args) =>
    exe == 'bash' && args.contains('build_runner');

void main() {
  group('wantsCodegen', () {
    late Directory dir;
    late Workspace ws;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('agentctl_codegen_');
      ws = Workspace(dir.path, RecordingShell());
      ws.write('tool/agentctl/pubspec.yaml', _withBuildRunner);
    });
    tearDown(() => dir.deleteSync(recursive: true));

    test('wants it for a pending agentctl path under the flag', () {
      expect(
        wantsCodegen(ws, [
          'packages/demo/lib/demo.dart',
          _source,
        ], selfHosting: true),
        isTrue,
      );
    });

    test('does not want it without build_runner in the pubspec', () {
      ws.write('tool/agentctl/pubspec.yaml', _withoutBuildRunner);
      expect(wantsCodegen(ws, [_source], selfHosting: true), isFalse);
    });

    test('does not want it when nothing pending is in agentctl', () {
      expect(
        wantsCodegen(ws, [
          'packages/demo/lib/demo.dart',
          'tool/agentctl_trusted.sh',
        ], selfHosting: true),
        isFalse,
      );
    });

    test('does not want it without the flag', () {
      expect(wantsCodegen(ws, [_source], selfHosting: false), isFalse);
    });

    test('does not want it without an agentctl pubspec', () {
      File(p.join(dir.path, 'tool/agentctl/pubspec.yaml')).deleteSync();
      expect(wantsCodegen(ws, [_source], selfHosting: true), isFalse);
    });

    test('runs through the snapshot run.sh in tool/agentctl with the flag '
        'set (A17)', () async {
      final shell = RecordingShell();
      final paths = StatePaths(p.join(dir.path, 'state'));

      final r = await agentctlCodegen(
        Workspace(dir.path, shell),
        RunShLauncher(shell, paths),
        {'AGENT_SDK': '/sdk', 'AGENT_SELF_HOSTING': '1'},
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

    /// Step 01-01 of a self-hosted plan that changes agentctl itself.
    void agentctlStep() {
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile2(
          fields: {
            'packages': '[tool/agentctl]',
            'read': '[tool/agentctl/pubspec.yaml]',
            'files': '[$_source]',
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
      );
      shell = RecordingShell(passThrough: (exe, _) => exe == 'git');
      f.write('tool/agentctl/pubspec.yaml', _withBuildRunner);
      agentctlStep();
      f.write(
        'docs/specs/topic/requirements.md',
        f.ws
            .read('docs/specs/topic/requirements.md')
            .replaceFirst('status: Draft', 'status: Draft\nself_hosting: true'),
      );
      await f.git(['add', '.']);
      await f.git(['commit', '-q', '-m', 'agentctl pubspec']);
      await f.git(['push', '-q', 'origin', 'feat-topic']);
      await f.git(['push', '-q', 'origin', 'feat-topic:refs/heads/dev']);
      await f.git(['fetch', '-q', 'origin']);
      base = await f.git(['rev-parse', 'origin/dev']);
    });
    tearDown(() {
      f.dispose();
      origin.deleteSync(recursive: true);
      Directory(paths.dir).deleteSync(recursive: true);
    });

    /// Writers of the agentctl step touch agentctl; everyone else is the
    /// default agent.
    FakeRunner runner({bool touchAgentctl = true}) => FakeRunner((spec) {
      if (!touchAgentctl || spec.env['AGENT_STEP'] != '01-01') {
        return defaultAgent(f, spec);
      }
      switch (spec.role) {
        case 'test-writer':
          f.write('tool/agentctl/test/answer_test.dart', 'void main() {}\n');
        case 'implementer' || 'lint-fixer' || 'fixer':
          f.write(_source, 'class Model {}\n');
      }
      return result(spec, {'status': 'done', 'summary': '', 'notes': ''});
    });

    ChainRun run(FakeRunner runner, {List<String>? log}) {
      final ws = Workspace(f.dir.path, shell);
      final git = GitRepository(
        ws,
        InfraRetry(clock: FunctionClock(DateTime.now, (_) async {})),
      );
      final clock = FunctionClock(DateTime.now, (_) async {});
      final parts = chainParts(
        ws,
        paths,
        clock: clock,
        log: (l) => log?.add(l),
        root: TrustedRoot(f.dir.path, base),
      );
      return ChainRun(
        ws: ws,
        git: git,
        launcher: RunShLauncher(shell, paths),
        repo: parts.repo,
        ledger: parts.ledger,
        infra: parts.infra,
        selfHosting: true,
        root: TrustedRoot(f.dir.path, base),
        topic: 'topic',
        chainNumber: 1,
        paths: paths,
        github: FakeGitHub(),
        runner: runner,
        gates: FakeGates(),
        sdk: '/sdk',
        log: (l) => log?.add(l),
        clock: clock,
        resolveDependencies: () async {},
        checkSdk: () async => [],
        historyPath: p.join(paths.dir, 'history.jsonl'),
      );
    }

    /// A build_runner run that leaves a generated file behind.
    void generates() => shell.onCall(_isCodegen, (_) {
      f.write(_generated, '// generated\n');
      return const ProcResult(0, '', '');
    });

    List<int> codegenCalls() => [
      for (var i = 0; i < shell.calls.length; i++)
        if (_isCodegen(shell.calls[i].$1, shell.calls[i].$2)) i,
    ];

    /// The subjects of the commits that added [path].
    Future<List<String>> commitsAdding(String path) async =>
        (await f.git(['log', '--diff-filter=A', '--format=%s', '--', path]))
            .split('\n');

    test('an agent phase that touches agentctl runs build_runner there before '
        'the commit (A16)', () async {
      generates();

      expect(await run(runner()).run(), 0);

      expect(codegenCalls(), isNotEmpty);
      expect(
        shell.cwds[codegenCalls().first],
        p.join(f.dir.path, 'tool/agentctl'),
      );
      expect(await f.git(['status', '--porcelain']), isEmpty);
    });

    test('the generated files are staged in that phase commit (A16)', () async {
      generates();

      expect(await run(runner()).run(), 0);

      final generated = await commitsAdding(_generated);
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
        f.write('tool/agentctl/pubspec.yaml', _withoutBuildRunner);
        await f.git(['commit', '-qam', 'drop build_runner']);
        await f.git(['push', '-q', 'origin', 'feat-topic']);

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
      await f.git(['commit', '-qam', 'step in demo']);
      await f.git(['push', '-q', 'origin', 'feat-topic']);

      expect(await run(runner(touchAgentctl: false)).run(), 0);

      expect(codegenCalls(), isEmpty);
    });

    test('codegen runs through the snapshot run.sh with AGENT_SELF_HOSTING=1 '
        'and cwd tool/agentctl (A17)', () async {
      generates();

      expect(await run(runner()).run(), 0);

      final i = codegenCalls().first;
      expect(shell.calls[i].$1, 'bash');
      expect(shell.calls[i].$2, _codegenArgs(paths));
      expect(shell.envs[i]['AGENT_SELF_HOSTING'], '1');
      expect(shell.envs[i]['AGENT_SDK'], '/sdk');
      expect(shell.cwds[i], p.join(f.dir.path, 'tool/agentctl'));
    });

    test('a failing codegen is logged and the phase continues to its '
        'gate', () async {
      shell.on(_isCodegen, const ProcResult(1, '', 'build_runner broke'));
      final log = <String>[];

      expect(await run(runner(), log: log).run(), 0);

      expect(log.where((l) => l.contains('build_runner broke')), isNotEmpty);
      expect(await commitsAdding(_source), contains(contains('green')));
    });
  });
}
