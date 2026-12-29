import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/plan/domain/lessons/lesson_rules.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/host_profiles.dart';
import '../../../support/plan_builders.dart';
import '../../../support/recording_shell.dart';

class _FakeGit extends Fake implements GitRepositoryInterface {
  _FakeGit({
    this.base = const Right<Failure, String>('abc123'),
    this.hits = const <String>{},
    this.grepFailure = false,
  });

  final Either<Failure, String> base;
  final Set<String> hits;
  final bool grepFailure;

  final List<(String, String)> mergeBases = <(String, String)>[];
  final List<List<String>> grepCalls = <List<String>>[];

  @override
  Future<Either<Failure, String>> mergeBase(String a, String b) async {
    mergeBases.add((a, b));
    return base;
  }

  @override
  Future<Either<Failure, String>> out(List<String> args) async {
    grepCalls.add(args);
    if (grepFailure) {
      return const Left<Failure, String>(Failure.gate('grep failed'));
    }
    final String symbol = args[4];
    return Right<Failure, String>(
      hits.contains(symbol) ? 'packages/p/lib/a.dart\n' : '',
    );
  }
}

Workspace _newWs() =>
    Workspace('/w', RecordingShell(), files: MemoryFileStore())
      ..write('packages/p/pubspec.yaml', 'name: p\n');

Step _stepOf({
  String id = '01-01',
  String packages = 'p',
  String runner = '',
  List<String> cases = const <String>['`bar` returns 1'],
}) {
  final String caseLines = <String>[
    for (final String c in cases) '      - "$c"\n',
  ].join();
  final String source =
      '---\nid: $id\npackages: [$packages]\n$runner'
      'tests:\n  - file: packages/p/test/a_test.dart\n    cases:\n$caseLines'
      "---\n# $id\n\n## Do\n\n- x\n\n## Don't\n\n- y\n";
  return Step.parse('docs/specs/topic/chains/01-a/$id-a.md', source);
}

void main() {
  group('symbolsAtBase', () {
    test('a symbol grep finds under the package lib is at base', () async {
      final _FakeGit git = _FakeGit(hits: <String>{'bar'});
      final SymbolAtBase atBase = await symbolsAtBase(
        _newWs(),
        planOf(<List<Step>>[
          <Step>[_stepOf()],
        ]),
        git: git,
      );
      expect(atBase('packages/p', 'bar'), isTrue);
      expect(atBase('packages/p', 'baz'), isFalse);
      expect(git.grepCalls, <List<String>>[
        <String>[
          'grep',
          '-l',
          '-w',
          '-e',
          'bar',
          'abc123',
          '--',
          'packages/p/lib',
        ],
      ]);
    });

    test('a failed grep means the symbol is not at base', () async {
      final SymbolAtBase atBase = await symbolsAtBase(
        _newWs(),
        planOf(<List<Step>>[
          <Step>[_stepOf()],
        ]),
        git: _FakeGit(hits: <String>{'bar'}, grepFailure: true),
      );
      expect(atBase('packages/p', 'bar'), isFalse);
    });

    test('a failed merge-base searches HEAD instead', () async {
      final _FakeGit git = _FakeGit(
        base: const Left<Failure, String>(Failure.gate('no merge base')),
      );
      await symbolsAtBase(
        _newWs(),
        planOf(<List<Step>>[
          <Step>[_stepOf()],
        ]),
        git: git,
      );
      expect(git.grepCalls.single[5], 'HEAD');
    });

    test('an empty merge-base searches HEAD instead', () async {
      final _FakeGit git = _FakeGit(base: const Right<Failure, String>(''));
      await symbolsAtBase(
        _newWs(),
        planOf(<List<Step>>[
          <Step>[_stepOf()],
        ]),
        git: git,
      );
      expect(git.grepCalls.single[5], 'HEAD');
    });

    test(
      'the merge base is taken between HEAD and the host base branch',
      () async {
        useProfile(kDartProfile);
        final _FakeGit git = _FakeGit();
        await symbolsAtBase(
          _newWs(),
          planOf(<List<Step>>[
            <Step>[_stepOf()],
          ]),
          git: git,
        );
        expect(git.mergeBases, <(String, String)>[('HEAD', 'origin/main')]);
      },
    );

    test('a package and symbol pair is searched once', () async {
      final _FakeGit git = _FakeGit(hits: <String>{'bar'});
      final SymbolAtBase atBase = await symbolsAtBase(
        _newWs(),
        planOf(<List<Step>>[
          <Step>[
            _stepOf(cases: <String>['`bar` returns 1', '`Foo.bar()` throws']),
          ],
        ]),
        git: git,
      );
      expect(git.grepCalls, hasLength(1));
      expect(atBase('packages/p', 'bar'), isTrue);
    });

    test('the same symbol in two packages is searched once in each', () async {
      final Workspace ws = _newWs()
        ..write('packages/q/pubspec.yaml', 'name: q\n');
      final _FakeGit git = _FakeGit(hits: <String>{'bar'});
      await symbolsAtBase(
        ws,
        planOf(<List<Step>>[
          <Step>[_stepOf(), _stepOf(id: '01-02', packages: 'q')],
        ]),
        git: git,
      );
      expect(git.grepCalls, <List<String>>[
        <String>[
          'grep',
          '-l',
          '-w',
          '-e',
          'bar',
          'abc123',
          '--',
          'packages/p/lib',
        ],
        <String>[
          'grep',
          '-l',
          '-w',
          '-e',
          'bar',
          'abc123',
          '--',
          'packages/q/lib',
        ],
      ]);
    });

    test(
      'the same symbol in two steps of one package is searched once',
      () async {
        final _FakeGit git = _FakeGit(hits: <String>{'bar'});
        final SymbolAtBase atBase = await symbolsAtBase(
          _newWs(),
          planOf(<List<Step>>[
            <Step>[_stepOf(), _stepOf(id: '01-02')],
          ]),
          git: git,
        );
        expect(git.grepCalls, hasLength(1));
        expect(atBase('packages/p', 'bar'), isTrue);
      },
    );

    test(
      'an empty plan takes the merge base once and searches nothing',
      () async {
        final _FakeGit git = _FakeGit();
        await symbolsAtBase(_newWs(), planOf(<List<Step>>[]), git: git);
        expect(git.mergeBases, hasLength(1));
        expect(git.grepCalls, isEmpty);
      },
    );

    test(
      'only pending, agent, single-package cases with a subject are searched',
      () async {
        final _FakeGit git = _FakeGit(hits: <String>{'ok'});
        final SymbolAtBase atBase = await symbolsAtBase(
          _newWs(),
          planOf(<List<Step>>[
            <Step>[
              _stepOf(cases: <String>['plain text']),
              _stepOf(
                id: '01-02',
                runner: 'runner: human\n',
                cases: <String>['`hum` x'],
              ),
              _stepOf(
                id: '01-03',
                packages: 'p, q',
                cases: <String>['`multi` x'],
              ),
              _stepOf(id: '01-04', cases: <String>['`done` x']),
              _stepOf(id: '01-05', cases: <String>['`ok` x']),
            ],
          ]),
          git: git,
          done: <String>{'01-04'},
        );
        expect(git.grepCalls, <List<String>>[
          <String>[
            'grep',
            '-l',
            '-w',
            '-e',
            'ok',
            'abc123',
            '--',
            'packages/p/lib',
          ],
        ]);
        expect(atBase('packages/p', 'hum'), isFalse);
        expect(atBase('packages/p', 'multi'), isFalse);
        expect(atBase('packages/p', 'done'), isFalse);
        expect(atBase('packages/p', 'ok'), isTrue);
      },
    );
  });

  group('lessonWarnings', () {
    test('passes-at-red warnings appear only when atBase is given', () {
      final Workspace ws = _newWs();
      final Plan plan = planOf(<List<Step>>[
        <Step>[_stepOf()],
      ]);
      expect(
        lessonWarnings(
          ws,
          plan,
        ).where((String w) => w.contains('already exists at base')),
        isEmpty,
      );
      expect(
        lessonWarnings(
          ws,
          plan,
          atBase: (String dir, String symbol) => symbol == 'bar',
        ).where((String w) => w.contains('already exists at base')),
        hasLength(1),
      );
    });

    test('a done step gets no passes-at-red warning', () {
      final Plan plan = planOf(<List<Step>>[
        <Step>[_stepOf()],
      ]);
      expect(
        lessonWarnings(
          _newWs(),
          plan,
          atBase: (String dir, String symbol) => true,
          done: <String>{'01-01'},
        ).where((String w) => w.contains('already exists at base')),
        isEmpty,
      );
    });
  });
}
