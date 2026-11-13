import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/polish_gate.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io_shell.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/recording_shell.dart';

Map<String, Object?> _snap(List<String> tests, int assertions) => {
  'tests': tests,
  'assertions': assertions,
};

void main() {
  group('snapshotRegressions', () {
    test('is empty when names and assertion counts hold', () {
      final s = {
        'a_test.dart': _snap(['test: x'], 3),
      };
      expect(
        snapshotRegressions(s, {
          'a_test.dart': _snap(['test: x'], 4),
        }),
        isEmpty,
      );
    });

    test('flags renamed, added, dropped assertions, deleted and new files', () {
      final before = {
        'a_test.dart': _snap(['test: x', 'test: y'], 3),
        'b_test.dart': _snap(['test: z'], 1),
      };
      final after = {
        'a_test.dart': _snap(['test: x', 'test: y2'], 2),
        'c_test.dart': _snap([], 0),
      };
      final out = snapshotRegressions(before, after);
      expect(out, hasLength(5));
      expect(
        out.join('\n'),
        allOf(
          contains('removed/renamed test: y'),
          contains('added test: y2'),
          contains('assertions dropped 3 → 2'),
          contains('b_test.dart was deleted'),
          contains('c_test.dart is a new test file'),
        ),
      );
    });
  });

  group('snapshotRegressions with allowRemoved', () {
    final before = {
      'packages/a/test/a_test.dart': _snap(['test: x', 'test: y'], 3),
      'packages/a/test/b_test.dart': _snap(['test: z'], 2),
    };

    test('ignores a removed test named by an allowed entry, and the '
        'assertions it took along', () {
      final after = {
        'packages/a/test/a_test.dart': _snap(['test: x'], 2),
        'packages/a/test/b_test.dart': _snap(['test: z'], 2),
      };
      expect(snapshotRegressions(before, after, allowRemoved: {'y'}), isEmpty);
      expect(
        snapshotRegressions(before, after, allowRemoved: {'test: y'}),
        isEmpty,
      );
    });

    test('ignores a renamed test the same way', () {
      final after = {
        'packages/a/test/a_test.dart': _snap(['test: x', 'test: y2'], 3),
        'packages/a/test/b_test.dart': _snap(['test: z'], 2),
      };
      expect(
        snapshotRegressions(
          before,
          after,
          allowAdditions: true,
          allowRemoved: {'y'},
        ),
        isEmpty,
      );
    });

    test('ignores a deleted file named by path, in full or by suffix', () {
      final after = {
        'packages/a/test/a_test.dart': _snap(['test: x', 'test: y'], 3),
      };
      for (final entry in ['packages/a/test/b_test.dart', 'test/b_test.dart']) {
        expect(
          snapshotRegressions(before, after, allowRemoved: {entry}),
          isEmpty,
          reason: entry,
        );
      }
    });

    test('still reports what no entry names', () {
      final after = {
        'packages/a/test/a_test.dart': _snap(['test: x'], 2),
      };
      final out = snapshotRegressions(before, after, allowRemoved: {'x2'});
      expect(
        out.join('\n'),
        allOf(
          contains('removed/renamed test: y'),
          contains('b_test.dart was deleted'),
        ),
      );
    });

    test('an assertion drop in a file with nothing allowed is reported', () {
      final after = {
        'packages/a/test/a_test.dart': _snap(['test: x'], 2),
        'packages/a/test/b_test.dart': _snap(['test: z'], 1),
      };
      final out = snapshotRegressions(before, after, allowRemoved: {'y'});
      expect(out, ['packages/a/test/b_test.dart: assertions dropped 2 → 1']);
    });
  });

  test('Diagnostic.parse reads machine format relative to the root', () {
    final d = Diagnostic.parse(
      'INFO|LINT|PREFER_FINAL_LOCALS|/r/packages/core/lib/a.dart|4|12|3|Local variables should be final.',
      '/r',
    )!;
    expect(
      '$d',
      'info prefer_final_locals packages/core/lib/a.dart:4 Local variables should be final.',
    );
    expect(Diagnostic.parse('Analyzing core...', '/r'), isNull);
  });

  test(
    'directDependents lists the packages whose pubspec names one of dirs',
    () {
      final dir = Directory.systemTemp.createTempSync('dependents_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final ws =
          Workspace(dir.path, const IoShell(), files: const IoFileStore())
            ..write('packages/core/pubspec.yaml', 'name: core\n')
            ..write(
              'packages/design/pubspec.yaml',
              'name: design\ndependencies:\n  core: {path: ../core}\n',
            )
            ..write(
              'packages/feature_x/pubspec.yaml',
              'name: feature_x\ndependencies:\n  design: any\n'
                  'dev_dependencies:\n  core: any\n',
            )
            ..write(
              'apps/smriti/pubspec.yaml',
              'name: smriti\ndependencies:\n  design: any\n',
            );
      expect(directDependents(ws, ['packages/core']), [
        'packages/design',
        'packages/feature_x',
      ]);
      expect(directDependents(ws, ['packages/design']), [
        'apps/smriti',
        'packages/feature_x',
      ]);
      expect(directDependents(ws, ['packages/feature_x']), isEmpty);
    },
  );

  group('polish --then-verify', () {
    late Fixture f;
    late RecordingShell shell;
    late StepContext ctx;

    setUp(() async {
      f = await Fixture.create();
      shell = RecordingShell(passThrough: (exe, _) => exe == 'git');
      final ws = Workspace(f.dir.path, shell, files: const IoFileStore());
      ctx = await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws));
    });
    tearDown(() => f.dispose());

    Iterable<String> calls(String exe, String first) => [
      for (final (e, a) in shell.calls)
        if (e == exe && a.isNotEmpty && a.first == first) a.join(' '),
    ];

    test('a clean polish goes straight on to the verify checks, with one '
        'analyzer run', () async {
      final r = await polish(ctx, thenVerify: true);

      expect(r.gate, 'polish-verify');
      expect(r.ok, isTrue, reason: r.summary);
      expect(calls('dart', 'analyze'), hasLength(1));
      expect(calls('flutter', 'test'), hasLength(1));
    });

    test('with a diagnostic it returns the polish verdict and runs no '
        'verify check', () async {
      shell.on(
        (e, a) => e == 'dart' && a.first == 'analyze',
        ProcResult(
          0,
          'INFO|LINT|PREFER_FINAL_LOCALS|${f.dir.path}/packages/demo/lib/'
              'demo.dart|4|12|3|Local variables should be final.',
          '',
        ),
      );

      final r = await polish(ctx, thenVerify: true);

      expect(r.gate, 'polish');
      expect(r.ok, isFalse);
      expect(r.summary, contains('1 analyzer diagnostic'));
      expect(calls('flutter', 'test'), isEmpty);
    });

    test(
      'a verify failure after a clean polish is the verify verdict',
      () async {
        shell.on(
          (e, a) => e == 'flutter',
          ProcResult(
            1,
            [
              '{"type":"suite","suite":{"id":0,"path":"test/a_test.dart"}}',
              '{"type":"testStart","test":{"id":1,"name":"adds","suiteID":0}}',
              '{"type":"testDone","testID":1,"result":"failure"}',
            ].join('\n'),
            '',
          ),
        );

        final r = await polish(ctx, thenVerify: true);

        expect(r.gate, 'polish-verify');
        expect(r.ok, isFalse);
        expect(r.summary, contains('fail'));
      },
    );

    test('without the flag polish stops after its own verdict', () async {
      final r = await polish(ctx);

      expect(r.gate, 'polish');
      expect(calls('flutter', 'test'), isEmpty);
    });

    test("a clean polish-verify's data keys are diagnostics, "
        'boundary_violations, then failing_tests (A6)', () async {
      final r = await polish(ctx, thenVerify: true);

      expect(r.gate, 'polish-verify');
      expect(r.data.keys.toList(), [
        'diagnostics',
        'boundary_violations',
        'failing_tests',
      ]);
      final json = jsonEncode(r.toJson());
      expect(
        json.indexOf('"failing_tests"'),
        greaterThan(json.indexOf('"boundary_violations"')),
      );
    });
  });
  group('polish --then-verify in tool/agentctl', () {
    late Fixture f;
    late RecordingShell shell;
    late StepContext ctx;

    Future<void> setUpPackage({required bool flutter}) async {
      f = await Fixture.create();
      final dir = flutter ? 'packages/demo' : 'tool/agentctl';
      if (!flutter) {
        f.write(
          'tool/agentctl/pubspec.yaml',
          'name: agentctl\nversion: 0.1.0\ndev_dependencies:\n  test: any\n',
        );
        f.write('tool/agentctl/lib/a.dart', 'int a() => 1;\n');
        f.write('tool/agentctl/test/named_test.dart', '// named\n');
        f.write('tool/agentctl/test/untouched_test.dart', '// untouched\n');
        f.write('tool/agentctl/test/touched_test.dart', '// touched\n');
      } else {
        f.write('packages/demo/test/touched_test.dart', '// touched\n');
        f.write('packages/demo/test/untouched_test.dart', '// untouched\n');
      }
      f.write(
        'docs/specs/topic/chains/01-first/01-03-c.md',
        stepFile2(
          id: '01-03',
          fields: {
            'packages': '[$dir]',
            'files': '[$dir/lib/${flutter ? 'demo' : 'a'}.dart]',
            'tests': '\n  - file: $dir/test/named_test.dart\n    cases: ["x"]',
          },
        ),
      );
      await f.git(['add', '.']);
      await f.git(['commit', '-q', '-m', 'base']);
      f.write('$dir/test/touched_test.dart', '// touched, changed\n');
      shell = RecordingShell(passThrough: (exe, _) => exe == 'git');
      final ws = Workspace(f.dir.path, shell, files: const IoFileStore());
      ctx = await StepContext.load(ws, 'topic', '01-03', git: gitFor(ws));
    }

    tearDown(() => f.dispose());

    Iterable<List<String>> runs(String exe) => [
      for (final (e, a) in shell.calls)
        if (e == exe && a.isNotEmpty && a.first == 'test') a,
    ];

    test('polish verify in tool/agentctl runs only the named and touched '
        'test files (A19)', () async {
      await setUpPackage(flutter: false);
      final r = await polish(ctx, thenVerify: true);

      expect(r.ok, isTrue, reason: r.summary);
      expect(shell.calls.where((c) => c.$1 == 'flutter'), isEmpty);
      final run = runs('dart').single;
      expect(run.sublist(run.indexOf('60s') + 1), [
        'test/named_test.dart',
        'test/touched_test.dart',
      ]);
      expect(
        shell.cwds[shell.calls.indexWhere((c) => c.$2.first == 'test')],
        endsWith('tool/agentctl'),
      );
    });

    test(
      'polish verify in tool/agentctl fails on an analyzer info (A19)',
      () async {
        await setUpPackage(flutter: false);
        shell.on(
          (e, a) => e == 'dart' && a.first == 'analyze',
          ProcResult(
            0,
            'INFO|LINT|PREFER_FINAL_LOCALS|${f.dir.path}/tool/agentctl/lib/'
                'a.dart|4|12|3|Local variables should be final.',
            '',
          ),
        );

        final r = await polish(ctx, thenVerify: true);

        expect(r.ok, isFalse);
        expect(r.summary, contains('1 analyzer diagnostic'));
        expect(runs('dart'), isEmpty);
      },
    );

    test('(guard) polish verify in a Flutter package still runs the whole '
        'package (A28)', () async {
      await setUpPackage(flutter: true);

      final r = await polish(ctx, thenVerify: true);

      expect(r.ok, isTrue, reason: r.summary);
      expect(runs('flutter').single, [
        'test',
        '--no-pub',
        '--reporter',
        'json',
        '--timeout',
        '60s',
      ]);
      expect(
        shell.calls.where(
          (c) => c.$2.contains('tool/check_import_boundaries.sh'),
        ),
        hasLength(1),
      );
    });

    test(
      'polish runs the import-boundary script for tool/agentctl (A1)',
      () async {
        await setUpPackage(flutter: false);

        await polish(ctx, thenVerify: true);

        final calls = shell.calls.where(
          (c) => c.$2.contains('tool/check_import_boundaries.sh'),
        );
        expect(calls, hasLength(1));
        expect(calls.single.$2, contains('tool/agentctl'));
      },
    );
  });
}
