import 'dart:io';

import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/chain/presentation/chain_run.dart';
import 'package:agentctl/src/chain/presentation/run/run_config.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/gate_tooling.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/data/repositories/config_repository.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/data/repositories/io_config_files.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/trusted_root.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/chain_run_harness.dart'
    show FakeGates, chainFixture, chainRun, defaultAgent;
import '../../support/fake_github.dart';
import '../../support/fake_runner.dart';
import '../../support/recording_shell.dart';

void main() {
  late Fixture f;
  late Directory sandbox;

  setUp(() async {
    f = await Fixture.create();
    sandbox = Directory.systemTemp.createTempSync('agentctl_trusted_');
  });
  tearDown(() {
    f.dispose();
    sandbox.deleteSync(recursive: true);
  });

  Future<String> rootAtMergeBase() async {
    final String sha = await f.git(<String>['rev-parse', 'HEAD']);
    await f.git(<String>['update-ref', 'refs/remotes/origin/dev', sha]);
    final String dir = p.join(sandbox.path, 'trusted');
    await f.git(<String>['worktree', 'add', '-q', '--detach', dir, sha]);
    return dir;
  }

  Future<TrustedRoot> resolve({
    bool selfHosting = true,
    Map<String, String> env = const <String, String>{},
  }) => TrustedRoot.resolve(
    f.ws,
    selfHosting: selfHosting,
    env: env,
    gitFor: (Workspace w) =>
        GitRepository(w, InfraRetry(clock: const SystemClock())),
  );

  Matcher gateError(String text) => throwsA(
    isA<GateError>().having(
      (GateError e) => e.message,
      'message',
      contains(text),
    ),
  );

  test('(guard) resolve without the flag reads the worktree and needs no '
      'env (A28)', () async {
    f.write('tool/agentctl/config.yaml', 'worktree\n');
    final TrustedRoot root = await resolve(selfHosting: false);
    expect(root.dir, f.dir.path);
    expect(root.ref, isNull);
    expect(root.read('tool/agentctl/config.yaml'), 'worktree\n');
  });

  test('resolve under the flag accepts a clean AGENT_TRUSTED_ROOT at the merge-base with origin/dev (A7)', () async {
    final String dir = await rootAtMergeBase();
    await f.git(<String>['commit', '-q', '--allow-empty', '-m', 'work']);
    final TrustedRoot root = await resolve(
      env: <String, String>{'AGENT_TRUSTED_ROOT': dir},
    );
    expect(root.dir, dir);
    expect(root.ref, await f.git(<String>['merge-base', 'HEAD', 'origin/dev']));
  });

  test('resolve under the flag fails when AGENT_TRUSTED_ROOT is unset '
      '(A7)', () async {
    await rootAtMergeBase();
    await expectLater(resolve(), gateError('starts through just chain'));
    await expectLater(
      resolve(env: <String, String>{'AGENT_TRUSTED_ROOT': ''}),
      gateError('starts through just chain'),
    );
  });

  test('resolve fails when AGENT_TRUSTED_ROOT is set but the committed '
      'flag is off (A7)', () async {
    final String dir = await rootAtMergeBase();
    await expectLater(
      resolve(
        selfHosting: false,
        env: <String, String>{'AGENT_TRUSTED_ROOT': dir},
      ),
      gateError('flag is off'),
    );
  });

  test('resolve under the flag asks for a restart when the root is at an '
      'older merge-base (A7)', () async {
    final String dir = await rootAtMergeBase();
    f.write('tool/agentctl/config.yaml', 'newer\n');
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-q', '-m', 'newer dev']);
    await f.git(<String>['update-ref', 'refs/remotes/origin/dev', 'HEAD']);
    await expectLater(
      resolve(env: <String, String>{'AGENT_TRUSTED_ROOT': dir}),
      throwsA(isA<RestartNeeded>()),
    );
  });

  test('resolve under the flag rejects a root with local changes', () async {
    final String dir = await rootAtMergeBase();
    File(p.join(dir, 'stray.txt')).writeAsStringSync('x');
    await expectLater(
      resolve(env: <String, String>{'AGENT_TRUSTED_ROOT': dir}),
      gateError('not clean'),
    );
  });

  test('read returns a file from the trusted root, not the worktree '
      '(A6)', () async {
    f.write('tool/agentctl/config.yaml', 'trusted\n');
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-q', '-m', 'config']);
    final String dir = await rootAtMergeBase();
    f.write('tool/agentctl/config.yaml', 'worktree\n');
    final TrustedRoot root = await resolve(
      env: <String, String>{'AGENT_TRUSTED_ROOT': dir},
    );
    expect(root.read('tool/agentctl/config.yaml'), 'trusted\n');
  });

  group('config.yaml', () {
    String config({int tokens = 1, int board = 7, String model = 'haiku'}) =>
        '''
board:
  owner: acme
  number: $board
  fields: {status: Status, priority: Priority, size: Size, estimate: Estimate, start: Start, target: Target}
  statuses: {backlog: Backlog, draft: Draft, ready: Ready, in_progress: In progress, in_review: In review, done: Done}
steps_per_day: 10
budgets:
  run_tokens: $tokens
ladder:
  - {model: $model, effort: low}
''';

    Future<TrustedRoot> trustedWith(String trusted, String worktree) async {
      f.write('tool/agentctl/config.yaml', trusted);
      await f.git(<String>['add', '.']);
      await f.git(<String>['commit', '-q', '-m', 'config']);
      final String dir = await rootAtMergeBase();
      f.write('tool/agentctl/config.yaml', worktree);
      return resolve(env: <String, String>{'AGENT_TRUSTED_ROOT': dir});
    }

    Future<void> flagTopic() async {
      f.write(
        'docs/specs/topic/requirements.md',
        '---\nself_hosting: true\n---\n# topic\n',
      );
      await f.git(<String>['add', '.']);
      await f.git(<String>['commit', '-q', '-m', 'flag']);
    }

    test('a self-hosted run loads budgets and the ladder from the trusted '
        'config.yaml (A6)', () async {
      final TrustedRoot root = await trustedWith(
        config(tokens: 222, model: 'opus'),
        config(tokens: 111, model: 'sonnet'),
      );

      final RunConfig run = loadRunConfig(
        f.ws,
        root,
        configFiles: IoConfigFiles(f.ws.files),
      );

      expect(run.budgets.runTokens, 222);
      expect(run.ladder.rungs.single.model, 'opus');
      expect(run.board!.board.number, 7);
    });

    test('a trusted root without config.yaml loads the defaults, not the '
        "worktree's", () async {
      final String dir = await rootAtMergeBase();
      f.write('tool/agentctl/config.yaml', config(tokens: 111));
      final TrustedRoot root = await resolve(
        env: <String, String>{'AGENT_TRUSTED_ROOT': dir},
      );

      final RunConfig run = loadRunConfig(
        f.ws,
        root,
        configFiles: IoConfigFiles(f.ws.files),
      );

      expect(run.board, isNull);
      expect(run.budgets.runTokens, const Budgets().runTokens);
    });

    test('a self-hosted run checks its plan against the trusted budgets '
        '(A6)', () async {
      final (Fixture g, Directory origin) = await chainFixture();
      addTearDown(() {
        g.dispose();
        origin.deleteSync(recursive: true);
      });
      final Directory state = Directory.systemTemp.createTempSync(
        'agentctl_state_',
      );
      addTearDown(() => state.deleteSync(recursive: true));
      g.write('tool/agentctl/config.yaml', 'budgets:\n  brief_tokens: 99999\n');

      final ChainRun run = chainRun(
        g,
        StatePaths(state.path, files: const IoFileStore()),
        runner: FakeRunner((AgentSpec spec) => defaultAgent(g, spec)),
        gates: FakeGates(),
        gh: FakeGitHub(),
        budgets: const Budgets(briefTokens: 1),
      );

      await expectLater(run.preflight(), gateError('over the 1-token budget'));
    });

    test('feature-run under the flag reads the board config from the trusted '
        'root (A6)', () async {
      f.write('tool/agentctl/config.yaml', config());
      await flagTopic();
      final String dir = await rootAtMergeBase();
      f.write('tool/agentctl/config.yaml', config(board: 99));

      final TrustedRoot root = await topicRoot(
        f.ws,
        'topic',
        env: <String, String>{'AGENT_TRUSTED_ROOT': dir},
        gitFor: (Workspace w) =>
            GitRepository(w, InfraRetry(clock: const SystemClock())),
      );

      const String rel = 'tool/agentctl/config.yaml';
      final ConfigRepository trusted = ConfigRepository(p.join(root.dir, rel));
      expect(trusted.board().orThrow()!.board.number, 7);
      expect(
        ConfigRepository(f.ws.abs(rel)).board().orThrow()!.board.number,
        99,
      );
    });

    test('topicRoot under the flag needs the launcher', () async {
      await flagTopic();
      await rootAtMergeBase();
      await expectLater(
        topicRoot(
          f.ws,
          'topic',
          env: const <String, String>{},
          gitFor: (Workspace w) =>
              GitRepository(w, InfraRetry(clock: const SystemClock())),
        ),
        gateError('starts through just chain'),
      );
    });

    test('(guard) without the flag config comes from the worktree '
        '(A28)', () async {
      f.write('tool/agentctl/config.yaml', config(tokens: 111, board: 99));

      final TrustedRoot root = await topicRoot(
        f.ws,
        'topic',
        env: const <String, String>{},
        gitFor: (Workspace w) =>
            GitRepository(w, InfraRetry(clock: const SystemClock())),
      );
      final RunConfig run = loadRunConfig(
        f.ws,
        root,
        configFiles: IoConfigFiles(f.ws.files),
      );

      expect(root.ref, isNull);
      expect(run.budgets.runTokens, 111);
      expect(run.board!.board.number, 99);
      final ConfigRepository repo = ConfigRepository(
        p.join(root.dir, 'tool/agentctl/config.yaml'),
      );
      expect(repo.board().orThrow()!.board.number, 99);
    });
  });

  group('prompts and templates', () {
    late Fixture g;
    late Directory origin;
    late StatePaths state;

    setUp(() async {
      (g, origin) = await chainFixture();
      state = StatePaths(
        Directory.systemTemp.createTempSync('agentctl_state_').path,
        files: const IoFileStore(),
      );
    });
    tearDown(() {
      g.dispose();
      origin.deleteSync(recursive: true);
      Directory(state.dir).deleteSync(recursive: true);
    });

    Future<void> commitWorktree(Map<String, String> files) async {
      files.forEach(g.write);
      await g.git(<String>['add', '.']);
      await g.git(<String>['commit', '-q', '-m', 'agent edits tooling']);
      await g.git(<String>['push', '-q', 'origin', 'feat-topic']);
    }

    TrustedRoot trustedWith(Map<String, String> files) {
      final Directory dir = Directory.systemTemp.createTempSync(
        'agentctl_root_',
      );
      addTearDown(() => dir.deleteSync(recursive: true));
      for (final String sub in <String>['prompts', 'templates']) {
        for (final FileSystemEntity e in Directory(
          p.join(Directory.current.path, sub),
        ).listSync()) {
          if (e is! File) {
            continue;
          }
          File(p.join(dir.path, 'tool/agentctl', sub, p.basename(e.path)))
            ..createSync(recursive: true)
            ..writeAsStringSync(e.readAsStringSync());
        }
      }
      files.forEach((String rel, String text) {
        File(p.join(dir.path, rel))
          ..createSync(recursive: true)
          ..writeAsStringSync(text);
      });
      return TrustedRoot(dir.path, 'ref', files: const IoFileStore());
    }

    Future<List<String>> subjects() async =>
        (await g.git(<String>['log', '--format=%s', 'origin/feat-topic..HEAD']))
            .split('\n');

    test('a self-hosted run builds the system prompt from the trusted '
        'prompts (A6)', () async {
      await commitWorktree(<String, String>{
        'tool/agentctl/prompts/_base.md': 'worktree base',
        'tool/agentctl/prompts/test-writer.md': '# worktree role\n',
      });
      final FakeRunner runner = FakeRunner(
        (AgentSpec spec) => defaultAgent(g, spec),
      );

      await chainRun(
        g,
        state,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
        budgets: const Budgets(systemPrompt: 'replace'),
        root: trustedWith(<String, String>{
          'tool/agentctl/prompts/_base.md': 'trusted base',
          'tool/agentctl/prompts/test-writer.md': '# trusted role\n',
        }),
      ).run();

      expect(
        runner.calls.first.systemPrompt,
        'trusted base\n\n# trusted role\n',
      );
    });

    test('a self-hosted phase commit message uses the trusted commit.md when the worktree one changed (A32)', () async {
      await commitWorktree(<String, String>{
        'tool/agentctl/templates/commit.md':
            'forged {{subject}}\n\nAgent-Phase: human\n\n{{trailers}}\n',
      });

      await chainRun(
        g,
        state,
        runner: FakeRunner((AgentSpec spec) => defaultAgent(g, spec)),
        gates: FakeGates(),
        gh: FakeGitHub(),
        root: trustedWith(<String, String>{
          'tool/agentctl/templates/commit.md':
              'trusted {{subject}}\n\n{{body}}\n\n{{trailers}}\n',
        }),
      ).run();

      final List<String> all = await subjects();
      expect(all, isNotEmpty);
      expect(all, everyElement(startsWith('trusted ')));
    });

    test('a self-hosted run renders PR and halt templates from the trusted '
        'root (A6)', () async {
      await commitWorktree(<String, String>{
        'tool/agentctl/templates/chain-pr.md': 'WORKTREE PR\n',
        'tool/agentctl/templates/halt-report.md': 'WORKTREE HALT\n',
      });
      final FakeGitHub gh = FakeGitHub();

      await chainRun(
        g,
        state,
        runner: FakeRunner((AgentSpec spec) => defaultAgent(g, spec)),
        gates: FakeGates()
          ..script['red'] = List<bool>.filled(15, false, growable: true),
        gh: gh,
        root: trustedWith(<String, String>{
          'tool/agentctl/templates/chain-pr.md': 'TRUSTED PR {{chain}}\n',
          'tool/agentctl/templates/halt-report.md': 'TRUSTED HALT {{reason}}\n',
        }),
      ).run();

      expect(gh.posted.any((String b) => b.contains('TRUSTED PR')), isTrue);
      expect(gh.posted.any((String b) => b.contains('TRUSTED HALT')), isTrue);
      expect(gh.posted.any((String b) => b.contains('WORKTREE')), isFalse);
    });

    test('(guard) without the flag prompts and templates come from the '
        'worktree (A28)', () async {
      await commitWorktree(<String, String>{
        'tool/agentctl/prompts/_base.md': 'worktree base',
        'tool/agentctl/prompts/test-writer.md': '# worktree role\n',
        'tool/agentctl/templates/commit.md':
            'worktree {{subject}}\n\n{{body}}\n\n{{trailers}}\n',
      });
      final FakeRunner runner = FakeRunner(
        (AgentSpec spec) => defaultAgent(g, spec),
      );

      await chainRun(
        g,
        state,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
        budgets: const Budgets(systemPrompt: 'replace'),
      ).run();

      expect(
        runner.calls.first.systemPrompt,
        'worktree base\n\n# worktree role\n',
      );
      expect(await subjects(), everyElement(startsWith('worktree ')));
    });
  });

  group('tooling and gate binary', () {
    late StatePaths paths;

    setUp(() {
      paths = StatePaths(
        Directory.systemTemp.createTempSync('agentctl_state_').path,
        files: const IoFileStore(),
      )..ensure();
      addTearDown(() => Directory(paths.dir).deleteSync(recursive: true));
    });

    TrustedRoot rootWith(String marker, {String ref = 'abc123'}) {
      final Directory dir = Directory(p.join(sandbox.path, 'root-$marker'))
        ..createSync(recursive: true);
      void put(String rel) => File(p.join(dir.path, rel))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('#!/usr/bin/env zsh\n# $marker $rel\n');
      put('tool/agentctl/sandbox/run.sh');
      for (final String h in trustedHooks) {
        put('tool/agentctl/hooks/$h');
      }
      File(p.join(dir.path, 'tool/agentctl/config.yaml'))
          .writeAsStringSync('marker: $marker\n');
      return TrustedRoot(dir.path, ref, files: const IoFileStore());
    }

    Future<void> commitTooling(String marker) async {
      f.write(
        'tool/agentctl/sandbox/run.sh',
        '#!/usr/bin/env zsh\n# $marker\n',
      );
      for (final String h in trustedHooks) {
        f.write('tool/agentctl/hooks/$h', '#!/usr/bin/env zsh\n# $marker\n');
      }
      await f.git(<String>['add', '.']);
      await f.git(<String>['commit', '-q', '-m', 'tooling']);
    }

    test('snapshotTooling under the flag writes the trusted run.sh and '
        "pre_edit.sh, not HEAD's (A4)", () async {
      await commitTooling('head');
      final TrustedRoot root = rootWith('trusted');

      await snapshotTooling(f.ws, paths, root: root);

      expect(
        File(paths.runSh).readAsStringSync(),
        contains('trusted tool/agentctl/sandbox/run.sh'),
      );
      expect(
        File(p.join(paths.toolingDir, 'pre_edit.sh')).readAsStringSync(),
        contains('trusted tool/agentctl/hooks/pre_edit.sh'),
      );
      if (!Platform.isWindows) {
        expect(File(paths.runSh).statSync().modeString(), 'rwxr-xr-x');
      }
    });

    test("(guard) snapshotTooling without the flag writes HEAD's run.sh "
        '(A4, A28)', () async {
      await commitTooling('head');
      f.write('tool/agentctl/sandbox/run.sh', '#!/usr/bin/env zsh\n# evil\n');

      await snapshotTooling(
        f.ws,
        paths,
        root: TrustedRoot(f.dir.path, null, files: const IoFileStore()),
      );
      expect(File(paths.runSh).readAsStringSync(), contains('# head'));
      expect(File(paths.runSh).readAsStringSync(), isNot(contains('evil')));

      await snapshotTooling(f.ws, paths);
      expect(File(paths.runSh).readAsStringSync(), contains('# head'));
      expect(File(p.join(paths.binDir, 'config.yaml')).existsSync(), isFalse);
    });

    test('snapshotTooling under the flag copies the trusted config.yaml into '
        'the bin dir (A31)', () async {
      f.write('tool/agentctl/config.yaml', 'marker: worktree\n');
      await snapshotTooling(f.ws, paths, root: rootWith('trusted'));
      expect(
        File(p.join(paths.binDir, 'config.yaml')).readAsStringSync(),
        'marker: trusted\n',
      );
    });

    Future<RecordingShell> compileWith(
      TrustedRoot? root, {
      RecordingShell? shell,
    }) async {
      final RecordingShell s = shell ?? RecordingShell();
      await compileAgentctl(
        Workspace(f.dir.path, s, files: const IoFileStore()),
        paths,
        root: root,
      );
      return s;
    }

    void writeTrustedBin(String ref, String content) {
      File(paths.trustedBin)
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(content);
      File('${paths.trustedBin}.sha').writeAsStringSync('$ref\n');
    }

    test('compileAgentctl under the flag reuses the root-stamped launcher and ignores worktree edits (A5)', () async {
      f
        ..write('tool/agentctl/bin/agentctl.dart', 'void main() {}\n')
        ..write('tool/agentctl/lib/a.dart', 'int a = 1;\n');
      writeTrustedBin('abc123', 'launcher binary');

      final RecordingShell shell = await compileWith(rootWith('trusted'));
      expect(File(paths.agentctlBin).readAsStringSync(), 'launcher binary');
      expect(shell.calls, isEmpty);

      f.write('tool/agentctl/lib/a.dart', 'int a = 2;\n');
      final RecordingShell again = await compileWith(rootWith('trusted'));
      expect(File(paths.agentctlBin).readAsStringSync(), 'launcher binary');
      expect(again.calls, isEmpty);
    });

    test('compileAgentctl under the flag compiles root sources into the state dir when the launcher is stale', () async {
      writeTrustedBin('older', 'stale binary');
      final TrustedRoot root = rootWith('trusted');

      final RecordingShell shell = await compileWith(root);

      final (String exe, List<dynamic> args) = shell.calls.single;
      expect(exe, 'dart');
      expect(args, <String>[
        'compile',
        'exe',
        _kEntry,
        '-o',
        paths.agentctlBin,
      ]);
      expect(shell.cwds.single, root.dir);
      expect(File(paths.trustedBin).readAsStringSync(), 'stale binary');
    });

    test('(guard) compileAgentctl without the flag recompiles on a worktree '
        'lib edit (A28)', () async {
      f
        ..write('tool/agentctl/bin/agentctl.dart', 'void main() {}\n')
        ..write('tool/agentctl/lib/a.dart', 'int a = 1;\n');
      File(paths.agentctlBin).writeAsStringSync('binary');
      final RecordingShell shell = RecordingShell();

      await compileWith(null, shell: shell);
      await compileWith(
        TrustedRoot(f.dir.path, null, files: const IoFileStore()),
        shell: shell,
      );
      expect(shell.calls, hasLength(1));

      f.write('tool/agentctl/lib/a.dart', 'int a = 2;\n');
      await compileWith(null, shell: shell);
      expect(shell.calls, hasLength(2));
      expect(shell.calls.last.$1, 'dart');
    });
  });
}

const String _kEntry = 'tool/agentctl/bin/agentctl.dart';
