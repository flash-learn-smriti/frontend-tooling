import 'dart:io';

import 'package:agentctl/src/commands/polish.dart';
import 'package:agentctl/src/shell.dart';
import 'package:agentctl/src/step_context.dart';
import 'package:agentctl/src/workspace.dart';
import 'package:test/test.dart';

import '_fixture.dart';
import '_recording_shell.dart';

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
      final ws = Workspace(dir.path, const IoShell())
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
      ctx = await StepContext.load(
        Workspace(f.dir.path, shell),
        'topic',
        '01-01',
      );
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
  });
}
