import 'dart:io';

import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/presentation/feature_start.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/workspace/data/io/io_host_environment.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/fake_board.dart';
import '../../support/fake_github.dart';
import '../../support/recording_shell.dart';

const String _kTopicMessage = 'TOPIC must be snake_case, e.g. browse_page';

String _miseWarning(String wt) =>
    '⚠ mise trust failed for $wt: run `mise trust` in that worktree before using its mise tools';

void main() {
  late Fixture f;
  late List<String> said;

  setUp(() async {
    f = await Fixture.create();
    said = <String>[];
  });
  tearDown(() => f.dispose());

  Future<GateResult> start(String topic, {Workspace? ws}) => featureStart(
    ws ?? f.ws,
    topic,
    null,
    '/sdk',
    said.add,
    host: const MapHostEnvironment(<String, String>{'PATH': '/usr/bin:/bin'}),
    clock: const SystemClock(),
    repoFor: repoFor,
    gh: FakeGitHub(),
  );

  for (final String topic in <String>[
    'Browse',
    'browse-page',
    'browse page',
    '1browse',
    '_browse',
    '',
  ]) {
    test('refuses the topic "$topic" before any git or GitHub call', () async {
      await expectLater(
        start(topic),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            _kTopicMessage,
          ),
        ),
      );
      expect(said, isEmpty);
    });
  }

  test('refuses to run from a feature worktree', () async {
    final Workspace inWorktree = Workspace(
      p.join(f.dir.path, 'demo-wk-topic'),
      f.ws.shell,
      files: f.ws.files,
    );

    await expectLater(
      start('topic', ws: inWorktree),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          'run feature-start from the main checkout, not a worktree',
        ),
      ),
    );
    expect(said, isEmpty);
  });

  group('worktree and recipes', () {
    late Directory origin;
    late RecordingShell shell;
    late Workspace ws;
    late String wt;

    setUp(() async {
      origin = Directory.systemTemp.createTempSync('agentctl_origin_');
      await f.git(<String>['init', '-q', '--bare', origin.path]);
      await f.git(<String>['remote', 'add', 'origin', origin.path]);
      f
        ..write('.gitignore', '.dart_tool/\n')
        ..write('.dart_tool/hooks_runner/shared/x/download-1/lib.so', 'lib')
        ..write(
          'tool/agentctl/templates/commit.md',
          File('templates/commit.md').readAsStringSync(),
        );
      await f.git(<String>['add', '.']);
      await f.git(<String>['commit', '-q', '-m', 'ignore']);
      await f.git(<String>['push', '-q', 'origin', 'HEAD:refs/heads/dev']);
      shell = RecordingShell(passThrough: (String e, _) => e == 'git');
      ws = Workspace(f.dir.path, shell, files: f.ws.files);
      wt = worktreePathFor(f.dir.path, 'topic');
    });
    tearDown(() {
      origin.deleteSync(recursive: true);
      if (Directory(wt).existsSync()) {
        Directory(wt).deleteSync(recursive: true);
      }
    });

    Future<GateResult> start() => featureStart(
      ws,
      'topic',
      null,
      '/sdk',
      said.add,
      host: const MapHostEnvironment(<String, String>{'PATH': '/usr/bin:/bin'}),
      clock: const SystemClock(),
      repoFor: repoFor,
    );

    List<String> recipes() => <String>[
      for (final (String, List<dynamic>) c in shell.calls)
        if (c.$1 != 'git' && c.$1 != 'mise') '${c.$1} ${c.$2.join(' ')}',
    ];

    List<int> miseCalls() => <int>[
      for (int i = 0; i < shell.calls.length; i++)
        if (shell.calls[i].$1 == 'mise') i,
    ];

    test('runs the deps, codegen and format recipes in order in the worktree '
        'with the SDK first on PATH', () async {
      final GateResult r = await start();

      expect(r.ok, isTrue, reason: r.summary);
      expect(recipes(), <String>[
        'flutter pub get',
        'just codegen',
        'just format',
      ]);
      final List<int> at = <int>[
        for (int i = 0; i < shell.calls.length; i++)
          if (shell.calls[i].$1 != 'git') i,
      ];
      expect(
        <String?>[for (final int i in at) shell.cwds[i]],
        <String?>[wt, wt, wt],
      );
      expect(
        <Map<String, String>>[for (final int i in at) shell.envs[i]],
        <Map<String, String>>[
          <String, String>{'PATH': '/sdk/bin:/usr/bin:/bin'},
          <String, String>{'PATH': '/sdk/bin:/usr/bin:/bin'},
          <String, String>{'PATH': '/sdk/bin:/usr/bin:/bin'},
        ],
      );
    });

    test('a failing codegen recipe stops feature-start before the format '
        'recipe runs', () async {
      shell.on(
        (String e, List<String> a) => e == 'just' && a.contains('codegen'),
        const ProcResult(1, 'codegen broke', ''),
      );

      await expectLater(
        start,
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            contains('just codegen failed:'),
          ),
        ),
      );
      expect(recipes(), <String>['flutter pub get', 'just codegen']);
    });

    test('creates the worktree on the feature branch from origin/dev and says '
        'so', () async {
      final GateResult r = await start();

      expect(r.ok, isTrue, reason: r.summary);
      expect(r.summary, 'worktree ready: $wt');
      expect(r.data['branch'], 'feat-topic');
      expect(said.first, '✔ worktree $wt on feat-topic');
      expect(
        await f.git(<String>['-C', wt, 'branch', '--show-current']),
        'feat-topic',
      );
      expect(
        await f.git(<String>[
          'ls-remote',
          '--heads',
          origin.path,
          'feat-topic',
        ]),
        contains('refs/heads/feat-topic'),
      );
    });

    test('a second run reuses the worktree and says so', () async {
      await start();
      said.clear();

      final GateResult r = await start();

      expect(r.ok, isTrue, reason: r.summary);
      expect(said.first, '• worktree $wt already exists');
    });

    test('codegen output left in the worktree is committed as a regeneration '
        'and pushed', () async {
      shell.onCall(
        (String e, List<String> a) => e == 'just' && a.contains('codegen'),
        (List<String> _) {
          File(p.join(wt, 'packages/demo/lib/gen.dart'))
            ..createSync(recursive: true)
            ..writeAsStringSync('int gen() => 1;\n');
          return const ProcResult(0, '', '');
        },
      );

      final GateResult r = await start();

      expect(r.ok, isTrue, reason: r.summary);
      expect(
        await f.git(<String>['log', '-1', '--format=%s', 'origin/feat-topic']),
        'chore(topic): regenerate code',
      );
      expect(
        said,
        contains('✔ committed regenerated code that was stale on dev'),
      );
    });

    test('a worktree without a mise.toml gets no mise call', () async {
      final GateResult r = await start();

      expect(r.ok, isTrue, reason: r.summary);
      expect(miseCalls(), isEmpty);
    });

    group('mise trust', () {
      setUp(() async {
        f.write('mise.toml', '[tools]\ngh = "latest"\n');
        await f.git(<String>['add', 'mise.toml']);
        await f.git(<String>['commit', '-q', '-m', 'mise']);
        await f.git(<String>['push', '-q', 'origin', 'HEAD:refs/heads/dev']);
      });

      test('trusts the new worktree mise.toml once, in the worktree, before '
          'any recipe runs', () async {
        final GateResult r = await start();

        expect(r.ok, isTrue, reason: r.summary);
        final List<int> trust = miseCalls();
        expect(trust, hasLength(1));
        expect(shell.calls[trust.single].$2, <String>[
          'trust',
          p.join(wt, 'mise.toml'),
        ]);
        expect(shell.cwds[trust.single], wt);
        final int firstRecipe = shell.calls.indexWhere(
          ((String, List<dynamic>) c) => c.$1 != 'git' && c.$1 != 'mise',
        );
        expect(trust.single, lessThan(firstRecipe));
      });

      test('a failing mise trust does not stop feature-start and says one line '
          'naming the worktree and mise trust', () async {
        shell.on(
          (String e, List<String> a) => e == 'mise',
          const ProcResult(1, '', 'untrusted'),
        );

        final GateResult r = await start();

        expect(r.ok, isTrue, reason: r.summary);
        expect(said.where((String l) => l.contains('mise')), <String>[
          _miseWarning(wt),
        ]);
      });

      test('a missing mise does not stop feature-start and says the same one '
          'line', () async {
        shell.on(
          (String e, List<String> a) => e == 'mise',
          const ProcResult(127, '', 'mise: No such file or directory'),
        );

        final GateResult r = await start();

        expect(r.ok, isTrue, reason: r.summary);
        expect(said.where((String l) => l.contains('mise')), <String>[
          _miseWarning(wt),
        ]);
      });

      test('an existing worktree gets its mise.toml trusted when feature-start '
          'continues with it', () async {
        await start();
        final int before = miseCalls().length;
        said.clear();

        final GateResult r = await start();

        expect(r.ok, isTrue, reason: r.summary);
        expect(said.first, '• worktree $wt already exists');
        final List<int> trust = miseCalls();
        expect(trust, hasLength(before + 1));
        expect(shell.cwds[trust.last], wt);
      });
    });
  });

  group('requirements, blockers and new-spec', () {
    late Directory origin;
    late RecordingShell shell;
    late Workspace ws;
    late String wt;

    setUp(() async {
      origin = Directory.systemTemp.createTempSync('agentctl_origin_');
      await f.git(<String>['init', '-q', '--bare', origin.path]);
      await f.git(<String>['remote', 'add', 'origin', origin.path]);
      f
        ..write('.gitignore', '.dart_tool/\n')
        ..write('.dart_tool/hooks_runner/shared/x/download-1/lib.so', 'lib')
        ..write(
          'tool/agentctl/templates/commit.md',
          File('templates/commit.md').readAsStringSync(),
        );
      await f.git(<String>['add', '.']);
      await f.git(<String>['commit', '-q', '-m', 'templates']);
      await f.git(<String>['push', '-q', 'origin', 'HEAD:refs/heads/dev']);
      shell = RecordingShell(passThrough: (String e, _) => e == 'git');
      ws = Workspace(f.dir.path, shell, files: f.ws.files);
      wt = worktreePathFor(f.dir.path, 'fresh');
    });
    tearDown(() {
      origin.deleteSync(recursive: true);
      if (Directory(wt).existsSync()) {
        Directory(wt).deleteSync(recursive: true);
      }
    });

    Future<GateResult> startFresh({
      String? issue,
      bool force = false,
      FakeGitHub? gh,
      FakeBoard? board,
    }) => featureStart(
      ws,
      'fresh',
      issue,
      '/sdk',
      said.add,
      host: const MapHostEnvironment(<String, String>{'PATH': '/usr/bin:/bin'}),
      clock: const SystemClock(),
      repoFor: repoFor,
      gh: gh,
      board: board,
      force: force,
    );

    void writeFreshRequirements() {
      f.write(
        'docs/specs/fresh/requirements.md',
        '---\nstatus: Draft\n---\n# Fresh\n\n'
            '| | |\n| --- | --- |\n'
            '| **GitHub issue** | [#5](https://github.com/o/r/issues/5) |\n\n'
            '## Overview\n\n',
      );
    }

    test('commits the requirements before the push, so the pushed branch '
        'has them', () async {
      writeFreshRequirements();

      final GateResult r = await startFresh();

      expect(r.ok, isTrue, reason: r.summary);
      expect(
        await f.git(<String>[
          '--git-dir',
          origin.path,
          'log',
          '--format=%s',
          'feat-fresh',
        ]),
        contains('docs(fresh): requirements'),
      );
      expect(
        await f.git(<String>[
          '--git-dir',
          origin.path,
          'ls-tree',
          '--name-only',
          'feat-fresh',
          'docs/specs/fresh/',
        ]),
        'docs/specs/fresh/requirements.md',
      );
    });

    test('warns that the worktree is not git-ignored in the parent of the '
        'main checkout', () async {
      writeFreshRequirements();

      await startFresh();

      expect(
        said,
        contains(
          '⚠ ${p.basename(wt)} is not git-ignored in '
          '${p.dirname(f.dir.path)} — add "*-wk-*/" to its .gitignore',
        ),
      );
    });

    test('a blocked issue refuses before any branch, worktree or board change', () async {
      final FakeGitHub gh = FakeGitHub()..blockedByLinks[5] = <int>{7};
      final FakeBoard board = FakeBoard();

      final GateResult r = await startFresh(issue: '5', gh: gh, board: board);

      expect(r.ok, isFalse);
      expect(
        r.summary,
        'feature #5 is blocked by open #7 — finish them first or pass FORCE=1',
      );
      expect(said, isEmpty);
      expect(board.events, isEmpty);
      expect(Directory(wt).existsSync(), isFalse);
      expect(
        (await f.ws.run('git', <String>[
          'rev-parse',
          '--verify',
          '-q',
          'feat-fresh',
        ])).ok,
        isFalse,
      );
      expect(
        await f.git(<String>[
          'ls-remote',
          '--heads',
          origin.path,
          'feat-fresh',
        ]),
        isEmpty,
      );
    });

    test('FORCE goes on past the open blocker, says so and records it on the '
        'requirements', () async {
      writeFreshRequirements();
      final FakeGitHub gh = FakeGitHub()
        ..blockedByLinks[5] = <int>{7}
        ..issues[5] = const Issue(5, 'https://github.com/o/r/issues/5', 'OPEN');
      final FakeBoard board = FakeBoard();

      final GateResult r = await startFresh(
        issue: '5',
        force: true,
        gh: gh,
        board: board,
      );

      expect(r.ok, isTrue, reason: r.summary);
      expect(said.first, '⚠ forced past #7');
      expect(board.events, <String>[
        'ensureReady',
        'ensureReady',
        'setStatus 5 draft',
      ]);
      expect(
        File(p.join(wt, 'docs/specs/fresh/requirements.md')).readAsStringSync(),
        contains('| **Forced start** | forced past #7 |'),
      );
    });

    test('a failing new-spec stops feature-start with its output', () async {
      shell.on(
        (String e, List<String> a) => e == 'dart' && a.contains('new-spec'),
        const ProcResult(1, 'boom', ''),
      );

      await expectLater(
        startFresh(),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            'new-spec failed: boom',
          ),
        ),
      );
    });
  });
}
