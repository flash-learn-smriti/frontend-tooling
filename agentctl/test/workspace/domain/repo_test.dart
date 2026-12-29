import 'dart:io';

import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/mocks.dart';
import '../../support/run_unit.dart';

const Map<String, String> _noEnv = <String, String>{};

MockGitRepositoryInterface _git({
  required List<Change> uncommitted,
  required List<List<String>> outs,
  List<Change> untracked = const <Change>[],
}) {
  final MockGitRepositoryInterface git = MockGitRepositoryInterface();
  when(git.uncommitted)
      .thenAnswer((_) async => Right<Failure, List<Change>>(uncommitted));
  when(git.untracked)
      .thenAnswer((_) async => Right<Failure, List<Change>>(untracked));
  when(() => git.out(any())).thenAnswer((Invocation i) async {
    outs.add(i.positionalArguments.first as List<String>);
    return const Right<Failure, String>('');
  });
  when(git.head)
      .thenAnswer((_) async => const Right<Failure, String>('abc123'));
  return git;
}

Repo _repo(
  RunUnit u,
  MockGitRepositoryInterface git, {
  Map<String, String> environment = _noEnv,
  void Function(LedgerRow row)? record,
  void Function(String line)? log,
}) => Repo(
  u.ws,
  environment: environment,
  git: git,
  record: record,
  log: log,
  read: (_) => 'S={{subject}}|B={{body}}|T={{trailers}}\n',
);

const Map<String, String> _greenStep = <String, String>{
  'Phase': 'green',
  'Step': '01-02',
};

void main() {
  setUpAll(() {
    registerFallbackValue(<String>[]);
  });

  test('a generated env.g.dart is no longer kept out of commits', () {
    expect(neverStaged('packages/core/lib/src/config/env/env.g.dart'), isFalse);
  });

  test('a commit with a change outside its scope and no step trailer halts at '
      'its phase with no step (A17)', () async {
    final RunUnit u = RunUnit();
    final MockGitRepositoryInterface git = MockGitRepositoryInterface();
    when(git.uncommitted).thenAnswer(
      (_) async => const Right<Failure, List<Change>>(<Change>[
        Change('A', 'packages/demo/lib/stray.dart'),
      ]),
    );
    when(
      git.untracked,
    ).thenAnswer((_) async => const Right<Failure, List<Change>>(<Change>[]));
    final Repo repo = Repo(
      u.ws,
      environment: const <String, String>{},
      git: git,
    );

    final Halt? halt = await repo
        .commit(
          subject: 'review',
          trailers: <String, String>{'Phase': 'review', 'Step': ''},
          scope: CommitScope(allowed: (_) => false),
        )
        .then<Halt?>((_) => null)
        .onError<Halt>((Halt e, _) => e);

    expect(halt, isNotNull);
    expect(halt!.where, 'review');
    expect(halt.step, '');
    expect(halt.reason, contains('A packages/demo/lib/stray.dart'));
  });

  group('commit', () {
    test('an out-of-scope change halts at its step, with the exact reason and '
        'no commit made', () async {
      final RunUnit u = RunUnit();
      final List<List<String>> outs = <List<String>>[];
      final Repo repo = _repo(
        u,
        _git(
          uncommitted: const <Change>[Change('M', 'packages/demo/lib/a.dart')],
          outs: outs,
        ),
      );

      await expectLater(
        repo.commit(
          subject: 's',
          trailers: _greenStep,
          scope: CommitScope(allowed: (_) => false),
        ),
        throwsA(
          isA<Halt>()
              .having((Halt h) => h.where, 'where', '01-02')
              .having((Halt h) => h.step, 'step', '01-02')
              .having((Halt h) => h.details, 'details', '')
              .having(
                (Halt h) => h.reason,
                'reason',
                'changes outside the allowed scope: M packages/demo/lib/a.dart',
              ),
        ),
      );
      expect(outs, isEmpty);
    });

    test('the out-of-scope reason names at most the first ten changes', () async {
      final RunUnit u = RunUnit();
      final List<Change> changes = <Change>[
        for (int i = 0; i < 12; i++)
          Change(
            'M',
            'packages/demo/lib/f${i.toString().padLeft(2, '0')}.dart',
          ),
      ];
      final Repo repo = _repo(
        u,
        _git(uncommitted: changes, outs: <List<String>>[]),
      );

      await expectLater(
        repo.commit(
          subject: 's',
          trailers: _greenStep,
          scope: CommitScope(allowed: (_) => false),
        ),
        throwsA(
          isA<Halt>().having(
            (Halt h) => h.reason,
            'reason',
            'changes outside the allowed scope: ${<String>['M packages/demo/lib/f00.dart', 'M packages/demo/lib/f01.dart', 'M packages/demo/lib/f02.dart', 'M packages/demo/lib/f03.dart', 'M packages/demo/lib/f04.dart', 'M packages/demo/lib/f05.dart', 'M packages/demo/lib/f06.dart', 'M packages/demo/lib/f07.dart', 'M packages/demo/lib/f08.dart', 'M packages/demo/lib/f09.dart'].join(', ')}',
          ),
        ),
      );
    });

    test('a deleted file halts when the phase may not delete, and the halt '
        'falls back to the phase when there is no step', () async {
      final RunUnit u = RunUnit();
      final Repo repo = _repo(
        u,
        _git(
          uncommitted: const <Change>[
            Change('D', 'packages/demo/lib/gone.dart'),
          ],
          outs: <List<String>>[],
        ),
      );

      await expectLater(
        repo.commit(
          subject: 's',
          trailers: <String, String>{'Phase': 'green', 'Step': ''},
          scope: CommitScope(allowed: (_) => true, allowDeletes: false),
        ),
        throwsA(
          isA<Halt>()
              .having((Halt h) => h.where, 'where', 'green')
              .having(
                (Halt h) => h.reason,
                'reason',
                'this phase may not delete files: packages/demo/lib/gone.dart',
              ),
        ),
      );
    });

    test('a deleted file is committed when the phase allows deletes', () async {
      final RunUnit u = RunUnit();
      final List<List<String>> outs = <List<String>>[];
      final Repo repo = _repo(
        u,
        _git(
          uncommitted: const <Change>[
            Change('D', 'packages/demo/lib/gone.dart'),
          ],
          outs: outs,
        ),
      );

      final String sha = await repo.commit(
        subject: 's',
        trailers: _greenStep,
        scope: CommitScope(allowed: (_) => true),
      );

      expect(sha, 'abc123');
      expect(outs.first, <String>[
        'rm',
        '--cached',
        '--ignore-unmatch',
        '--quiet',
        '--',
        'packages/demo/lib/gone.dart',
      ]);
    });

    test('generated drift outside the scope is reverted, logged and recorded, '
        'and the rest is committed', () async {
      final RunUnit u = RunUnit();
      final List<List<String>> outs = <List<String>>[];
      final List<LedgerRow> rows = <LedgerRow>[];
      final List<String> lines = <String>[];
      final Repo repo = _repo(
        u,
        _git(
          uncommitted: const <Change>[
            Change('M', 'packages/demo/lib/model.g.dart'),
            Change('M', 'packages/demo/lib/a.dart'),
          ],
          outs: outs,
        ),
        record: rows.add,
        log: lines.add,
      );

      await repo.commit(
        subject: 's',
        trailers: _greenStep,
        scope: CommitScope(
          allowed: (String p) => p == 'packages/demo/lib/a.dart',
        ),
      );

      expect(outs, <Object>[
        <String>['checkout', '--', 'packages/demo/lib/model.g.dart'],
        <String>['add', '--all', '--', 'packages/demo/lib/a.dart'],
        <Object>[
          'commit',
          '--no-verify',
          '--cleanup=strip',
          '-m',
          isA<String>(),
        ],
      ]);
      expect(lines, <String>[
        '  restored packages/demo/lib/model.g.dart: out of scope, drift from a tool',
      ]);
      expect(rows.map((LedgerRow r) => r.toJson()['kind']).toList(), <Object?>[
        'reverted',
      ]);
    });

    test('an untracked generated file is not drift, so it halts as out of '
        'scope and is never checked out', () async {
      final RunUnit u = RunUnit();
      final List<List<String>> outs = <List<String>>[];
      final Repo repo = _repo(
        u,
        _git(
          uncommitted: const <Change>[
            Change('A', 'packages/demo/lib/new.g.dart'),
          ],
          untracked: const <Change>[
            Change('?', 'packages/demo/lib/new.g.dart'),
          ],
          outs: outs,
        ),
      );

      await expectLater(
        repo.commit(
          subject: 's',
          trailers: _greenStep,
          scope: CommitScope(allowed: (_) => false),
        ),
        throwsA(
          isA<Halt>().having(
            (Halt h) => h.reason,
            'reason',
            'changes outside the allowed scope: A packages/demo/lib/new.g.dart',
          ),
        ),
      );
      expect(outs, isEmpty);
    });

    test(
      'a change the include filter drops is not checked against the scope',
      () async {
        final RunUnit u = RunUnit();
        final List<List<String>> outs = <List<String>>[];
        final Repo repo = _repo(
          u,
          _git(
            uncommitted: const <Change>[
              Change('M', 'docs/notes.md'),
              Change('M', 'packages/demo/lib/a.dart'),
            ],
            outs: outs,
          ),
        );

        await repo.commit(
          subject: 's',
          trailers: _greenStep,
          scope: CommitScope(
            allowed: (String p) => p == 'packages/demo/lib/a.dart',
            include: (Change c) => c.isDart,
          ),
        );

        expect(outs.first, <String>[
          'add',
          '--all',
          '--',
          'packages/demo/lib/a.dart',
        ]);
      },
    );

    test('a clean tree commits with --allow-empty, and the message carries the '
        'subject and body into the template', () async {
      final RunUnit u = RunUnit();
      final List<List<String>> outs = <List<String>>[];
      final Repo repo = _repo(
        u,
        _git(uncommitted: const <Change>[], outs: outs),
      );

      final String sha = await repo.commit(
        subject: 'feat(demo): step 01-02',
        body: 'details here',
        trailers: _greenStep,
        scope: CommitScope(allowed: (_) => true),
      );

      expect(sha, 'abc123');
      expect(outs, hasLength(1));
      expect(outs.single.take(5), <String>[
        'commit',
        '--no-verify',
        '--allow-empty',
        '--cleanup=strip',
        '-m',
      ]);
      expect(
        outs.single.last,
        startsWith('S=feat(demo): step 01-02|B=details here|T='),
      );
    });

    test('a secret in the commit message halts naming the secret, not its '
        'value', () async {
      final RunUnit u = RunUnit();
      final List<List<String>> outs = <List<String>>[];
      final Repo repo = _repo(
        u,
        _git(uncommitted: const <Change>[], outs: outs),
        environment: const <String, String>{
          'ANTHROPIC_API_KEY': 'sk-ant-0123456789abcdef',
        },
      );

      await expectLater(
        repo.commit(
          subject: 'use sk-ant-0123456789abcdef here',
          trailers: _greenStep,
          scope: CommitScope(allowed: (_) => true),
        ),
        throwsA(
          isA<Halt>()
              .having((Halt h) => h.where, 'where', '01-02')
              .having(
                (Halt h) => h.reason,
                'reason',
                'a secret value appears in the changes',
              )
              .having(
                (Halt h) => h.details,
                'details',
                'commit message: ANTHROPIC_API_KEY',
              ),
        ),
      );
      expect(outs, isEmpty);
    });

    test(
      'a secret in an added file halts with the path and the secret name',
      () async {
        final RunUnit u = RunUnit();
        u.files.write(
          '/w/packages/demo/lib/a.dart',
          'const k = "sk-ant-0123456789abcdef";',
        );
        final Repo repo = _repo(
          u,
          _git(
            uncommitted: const <Change>[
              Change('A', 'packages/demo/lib/a.dart'),
            ],
            untracked: const <Change>[Change('?', 'packages/demo/lib/a.dart')],
            outs: <List<String>>[],
          ),
          environment: const <String, String>{
            'ANTHROPIC_API_KEY': 'sk-ant-0123456789abcdef',
          },
        );

        await expectLater(
          repo.commit(
            subject: 's',
            trailers: _greenStep,
            scope: CommitScope(allowed: (_) => true),
          ),
          throwsA(
            isA<Halt>().having(
              (Halt h) => h.details,
              'details',
              'packages/demo/lib/a.dart: ANTHROPIC_API_KEY',
            ),
          ),
        );
      },
    );
  });

  group('protectedChanges', () {
    late Fixture f;

    setUp(() async {
      f = await Fixture.create();
      for (final MapEntry<String, String> e in <String, String>{
        'tool/agentctl/lib/x.dart': 'int x = 0;\n',
        'tool/setup/x.sh': 'echo 1\n',
        'justfile': 'default:\n',
      }.entries) {
        f.write(e.key, e.value);
      }
      await f.git(<String>['add', '.']);
      await f.git(<String>['commit', '-q', '-m', 'tooling']);
    });

    tearDown(() => f.dispose());

    test('a clean tree reports nothing', () async {
      expect(await repoFor(f.ws).protectedChanges(), isEmpty);
    });

    test('a modified protected file is reported as its trimmed porcelain '
        'status and path', () async {
      f.write('tool/setup/x.sh', 'echo 2\n');

      expect(await repoFor(f.ws).protectedChanges(), <String>[
        'M tool/setup/x.sh',
      ]);
    });

    test('every untracked file under a protected directory is listed, not '
        'just the directory', () async {
      f
        ..write('tool/setup/deep/a.sh', 'echo a\n')
        ..write('tool/setup/deep/b.sh', 'echo b\n');

      expect(await repoFor(f.ws).protectedChanges(), <String>[
        '?? tool/setup/deep/a.sh',
        '?? tool/setup/deep/b.sh',
      ]);
    });

    test('a staged rename inside the protected paths is reported once, by its '
        'new name', () async {
      await f.git(<String>['mv', 'tool/setup/x.sh', 'tool/setup/y.sh']);

      expect(await repoFor(f.ws).protectedChanges(), <String>[
        'R  tool/setup/y.sh',
      ]);
    });

    test('a staged move out of the protected paths is reported by its old '
        'protected path', () async {
      f.write('scratch/keep.txt', 'k\n');
      await f.git(<String>['mv', 'tool/setup/x.sh', 'scratch/x.sh']);

      expect(await repoFor(f.ws).protectedChanges(), <String>[
        'D  tool/setup/x.sh',
      ]);
    });

    test('.git is reported when the workspace names a git dir that is a link '
        'to the real one', () async {
      final String link = p.join(f.dir.path, 'gitlink');
      Link(link).createSync(p.join(f.dir.path, '.git'));
      final Workspace ws = Workspace(
        f.ws.root,
        f.ws.shell,
        files: f.ws.files,
        gitDir: link,
      );

      expect(await repoFor(ws).protectedChanges(), <String>['.git']);
    });
  });

  group('commit on a real repository', () {
    late Fixture f;

    setUp(() async {
      f = await Fixture.create();
    });

    tearDown(() => f.dispose());

    Repo realRepo() => Repo(
      f.ws,
      environment: const <String, String>{
        'ANTHROPIC_API_KEY': 'sk-ant-0123456789abcdef',
      },
      git: gitFor(f.ws),
      read: (_) => 'S={{subject}}|B={{body}}|T={{trailers}}\n',
    );

    Future<String> head() => f.git(<String>['rev-parse', 'HEAD']);

    Future<String> staged() =>
        f.git(<String>['diff', '--cached', '--name-only']);

    test('an out-of-scope change halts before generated drift is reverted, and '
        'the drift stays on disk', () async {
      f.write('packages/demo/lib/model.g.dart', 'int model = 1;\n');
      await f.git(<String>['add', '.']);
      await f.git(<String>['commit', '-q', '-m', 'generated']);
      f
        ..write('packages/demo/lib/model.g.dart', 'int model = 2;\n')
        ..write('packages/demo/lib/demo.dart', 'int answer() => 1;\n');
      final String before = await head();

      await expectLater(
        realRepo().commit(
          subject: 's',
          trailers: _greenStep,
          scope: CommitScope(allowed: (_) => false),
        ),
        throwsA(
          isA<Halt>().having(
            (Halt h) => h.reason,
            'reason',
            'changes outside the allowed scope: M packages/demo/lib/demo.dart',
          ),
        ),
      );

      expect(
        File(f.ws.abs('packages/demo/lib/model.g.dart')).readAsStringSync(),
        'int model = 2;\n',
      );
      expect(await head(), before);
      expect(await staged(), '');
    });

    test('a refused delete halts before a secret in the commit message is '
        'checked, and nothing is committed or staged', () async {
      f.delete('packages/demo/lib/demo.dart');
      final String before = await head();

      await expectLater(
        realRepo().commit(
          subject: 'use sk-ant-0123456789abcdef here',
          trailers: _greenStep,
          scope: CommitScope(allowed: (_) => true, allowDeletes: false),
        ),
        throwsA(
          isA<Halt>()
              .having(
                (Halt h) => h.reason,
                'reason',
                'this phase may not delete files: packages/demo/lib/demo.dart',
              )
              .having((Halt h) => h.details, 'details', ''),
        ),
      );

      expect(await head(), before);
      expect(await staged(), '');
    });

    test('a secret in a changed file halts the commit, names the file and the '
        'secret, and stages nothing', () async {
      f.write(
        'packages/demo/lib/demo.dart',
        'const String k = "sk-ant-0123456789abcdef";\n',
      );
      final String before = await head();

      await expectLater(
        realRepo().commit(
          subject: 's',
          trailers: _greenStep,
          scope: CommitScope(allowed: (_) => true),
        ),
        throwsA(
          isA<Halt>()
              .having(
                (Halt h) => h.reason,
                'reason',
                'a secret value appears in the changes',
              )
              .having(
                (Halt h) => h.details,
                'details',
                'packages/demo/lib/demo.dart: ANTHROPIC_API_KEY',
              ),
        ),
      );

      expect(await head(), before);
      expect(await staged(), '');
    });

    test('a secret in an added file halts the commit, names the file and the '
        'secret, and stages nothing', () async {
      f.write(
        'packages/demo/lib/new.dart',
        'const String k = "sk-ant-0123456789abcdef";\n',
      );
      final String before = await head();

      await expectLater(
        realRepo().commit(
          subject: 's',
          trailers: _greenStep,
          scope: CommitScope(allowed: (_) => true),
        ),
        throwsA(
          isA<Halt>()
              .having(
                (Halt h) => h.reason,
                'reason',
                'a secret value appears in the changes',
              )
              .having(
                (Halt h) => h.details,
                'details',
                'packages/demo/lib/new.dart: ANTHROPIC_API_KEY',
              ),
        ),
      );

      expect(await head(), before);
      expect(await staged(), '');
    });

    test(
      'a staged rename is committed, and the old path leaves the tree',
      () async {
        await f.git(<String>[
          'mv',
          'packages/demo/lib/demo.dart',
          'packages/demo/lib/renamed.dart',
        ]);
        final String before = await head();

        final String sha = await realRepo().commit(
          subject: 's',
          trailers: _greenStep,
          scope: CommitScope(allowed: (_) => true),
        );

        expect(sha, isNot(before));
        expect(sha, await head());
        expect(
          await f.git(<String>['ls-tree', '-r', '--name-only', 'HEAD']),
          isNot(contains('packages/demo/lib/demo.dart')),
        );
        expect(
          await f.git(<String>['ls-tree', '-r', '--name-only', 'HEAD']),
          contains('packages/demo/lib/renamed.dart'),
        );
        expect(await f.git(<String>['status', '--porcelain']), '');
      },
    );

    test(
      'an unstaged deletion is staged and committed with the rest',
      () async {
        f
          ..delete('packages/demo/lib/demo.dart')
          ..write('packages/demo/lib/other.dart', 'int other() => 2;\n');
        final String before = await head();

        final String sha = await realRepo().commit(
          subject: 's',
          trailers: _greenStep,
          scope: CommitScope(allowed: (_) => true),
        );

        expect(sha, isNot(before));
        expect(
          await f.git(<String>['ls-tree', '-r', '--name-only', 'HEAD']),
          isNot(contains('packages/demo/lib/demo.dart')),
        );
        expect(await f.git(<String>['status', '--porcelain']), '');
      },
    );

    Future<void> commitAll() async {
      await realRepo().commit(
        subject: 's',
        trailers: _greenStep,
        scope: CommitScope(allowed: (_) => true),
      );
    }

    test('a staged deletion whose file is re-created is committed as the '
        're-created content', () async {
      await f.git(<String>['rm', '--quiet', 'packages/demo/lib/demo.dart']);
      f.write('packages/demo/lib/demo.dart', 'int again() => 3;\n');

      await commitAll();

      expect(
        await f.git(<String>['show', 'HEAD:packages/demo/lib/demo.dart']),
        contains('again'),
      );
      expect(await f.git(<String>['status', '--porcelain']), '');
    });

    test(
      'paths with spaces and glob characters are staged literally',
      () async {
        f
          ..write('packages/demo/lib/a b.dart', 'int a() => 1;\n')
          ..write('packages/demo/lib/[x]*.dart', 'int x() => 1;\n')
          ..write('packages/demo/lib/other.dart', 'int o() => 1;\n');
        await f.git(<String>['add', '--all']);
        await f.git(<String>['commit', '--quiet', '-m', 'seed']);
        f
          ..delete('packages/demo/lib/a b.dart')
          ..delete('packages/demo/lib/[x]*.dart')
          ..write('packages/demo/lib/c d.dart', 'int c() => 1;\n');

        await commitAll();

        final String tree = await f.git(<String>[
          'ls-tree',
          '-r',
          '--name-only',
          'HEAD',
        ]);
        expect(tree, contains('packages/demo/lib/other.dart'));
        expect(tree, contains('packages/demo/lib/c d.dart'));
        expect(tree, isNot(contains('a b.dart')));
        expect(tree, isNot(contains('[x]*.dart')));
        expect(await f.git(<String>['status', '--porcelain']), '');
      },
    );

    test('a directory replaced by a file is committed', () async {
      f.write('packages/demo/lib/dir/inner.dart', 'int i() => 1;\n');
      await f.git(<String>['add', '--all']);
      await f.git(<String>['commit', '--quiet', '-m', 'seed']);
      Directory(p.join(f.dir.path, 'packages/demo/lib/dir'))
          .deleteSync(recursive: true);
      f.write('packages/demo/lib/dir', 'int d() => 1;\n');

      await commitAll();

      expect(
        await f.git(<String>['ls-tree', '-r', '--name-only', 'HEAD']),
        allOf(
          contains('packages/demo/lib/dir'),
          isNot(contains('packages/demo/lib/dir/inner.dart')),
        ),
      );
      expect(await f.git(<String>['status', '--porcelain']), '');
    });

    test(
      'a partially staged file is committed with its working copy',
      () async {
        f.write('packages/demo/lib/demo.dart', 'int one() => 1;\n');
        await f.git(<String>['add', 'packages/demo/lib/demo.dart']);
        f.write('packages/demo/lib/demo.dart', 'int two() => 2;\n');

        await commitAll();

        expect(
          await f.git(<String>['show', 'HEAD:packages/demo/lib/demo.dart']),
          contains('two'),
        );
        expect(await f.git(<String>['status', '--porcelain']), '');
      },
    );

    test('a staged rename is checked against the scope by its old path too', () async {
      await f.git(<String>[
        'mv',
        'packages/demo/lib/demo.dart',
        'packages/demo/lib/renamed.dart',
      ]);
      final String before = await head();

      await expectLater(
        realRepo().commit(
          subject: 's',
          trailers: _greenStep,
          scope: CommitScope(
            allowed: (String p) => p == 'packages/demo/lib/renamed.dart',
          ),
        ),
        throwsA(
          isA<Halt>().having(
            (Halt h) => h.reason,
            'reason',
            'changes outside the allowed scope: D packages/demo/lib/demo.dart',
          ),
        ),
      );

      expect(await head(), before);
    });
  });
}
