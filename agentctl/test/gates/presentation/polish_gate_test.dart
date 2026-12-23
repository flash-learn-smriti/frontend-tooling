import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/polish_gate.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io_shell.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/recording_shell.dart';

final String _kBoundaryScript = Platform.isWindows
    ? 'tool/check_import_boundaries.ps1'
    : 'tool/check_import_boundaries.sh';

Map<String, Object?> _snap(List<String> tests, int assertions) =>
    <String, Object?>{'tests': tests, 'assertions': assertions};

void main() {
  group('snapshotRegressions', () {
    test('is empty when names and assertion counts hold', () {
      final Map<String, Map<String, Object?>> s =
          <String, Map<String, Object?>>{
            'a_test.dart': _snap(<String>['test: x'], 3),
          };
      expect(
        snapshotRegressions(s, <String, Object?>{
          'a_test.dart': _snap(<String>['test: x'], 4),
        }),
        isEmpty,
      );
    });

    test('flags renamed, added, dropped assertions, deleted and new files', () {
      final Map<String, Map<String, Object?>> before =
          <String, Map<String, Object?>>{
            'a_test.dart': _snap(<String>['test: x', 'test: y'], 3),
            'b_test.dart': _snap(<String>['test: z'], 1),
          };
      final Map<String, Map<String, Object?>> after =
          <String, Map<String, Object?>>{
            'a_test.dart': _snap(<String>['test: x', 'test: y2'], 2),
            'c_test.dart': _snap(<String>[], 0),
          };
      final List<String> out = snapshotRegressions(before, after);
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
    final Map<String, Map<String, Object?>> before =
        <String, Map<String, Object?>>{
          'packages/a/test/a_test.dart': _snap(<String>[
            'test: x',
            'test: y',
          ], 3),
          'packages/a/test/b_test.dart': _snap(<String>['test: z'], 2),
        };

    test('ignores a removed test named by an allowed entry, and the '
        'assertions it took along', () {
      final Map<String, Map<String, Object?>> after =
          <String, Map<String, Object?>>{
            'packages/a/test/a_test.dart': _snap(<String>['test: x'], 2),
            'packages/a/test/b_test.dart': _snap(<String>['test: z'], 2),
          };
      expect(
        snapshotRegressions(before, after, allowRemoved: <String>{'y'}),
        isEmpty,
      );
      expect(
        snapshotRegressions(before, after, allowRemoved: <String>{'test: y'}),
        isEmpty,
      );
    });

    test('ignores a renamed test the same way', () {
      final Map<String, Map<String, Object?>> after =
          <String, Map<String, Object?>>{
            'packages/a/test/a_test.dart': _snap(<String>[
              'test: x',
              'test: y2',
            ], 3),
            'packages/a/test/b_test.dart': _snap(<String>['test: z'], 2),
          };
      expect(
        snapshotRegressions(
          before,
          after,
          allowAdditions: true,
          allowRemoved: <String>{'y'},
        ),
        isEmpty,
      );
    });

    test('ignores a deleted file named by path, in full or by suffix', () {
      final Map<String, Map<String, Object?>> after =
          <String, Map<String, Object?>>{
            'packages/a/test/a_test.dart': _snap(<String>[
              'test: x',
              'test: y',
            ], 3),
          };
      for (final String entry in <String>[
        'packages/a/test/b_test.dart',
        'test/b_test.dart',
      ]) {
        expect(
          snapshotRegressions(before, after, allowRemoved: <String>{entry}),
          isEmpty,
          reason: entry,
        );
      }
    });

    test('still reports what no entry names', () {
      final Map<String, Map<String, Object?>> after =
          <String, Map<String, Object?>>{
            'packages/a/test/a_test.dart': _snap(<String>['test: x'], 2),
          };
      final List<String> out = snapshotRegressions(
        before,
        after,
        allowRemoved: <String>{'x2'},
      );
      expect(
        out.join('\n'),
        allOf(
          contains('removed/renamed test: y'),
          contains('b_test.dart was deleted'),
        ),
      );
    });

    test('an assertion drop in a file with nothing allowed is reported', () {
      final Map<String, Map<String, Object?>> after =
          <String, Map<String, Object?>>{
            'packages/a/test/a_test.dart': _snap(<String>['test: x'], 2),
            'packages/a/test/b_test.dart': _snap(<String>['test: z'], 1),
          };
      final List<String> out = snapshotRegressions(
        before,
        after,
        allowRemoved: <String>{'y'},
      );
      expect(out, <String>[
        'packages/a/test/b_test.dart: assertions dropped 2 → 1',
      ]);
    });
  });

  test('Diagnostic.parse reads machine format relative to the root', () {
    final Diagnostic d = Diagnostic.parse(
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
      final Directory dir = Directory.systemTemp.createTempSync('dependents_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final Workspace ws =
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
      expect(directDependents(ws, <String>['packages/core']), <String>[
        'packages/design',
        'packages/feature_x',
      ]);
      expect(directDependents(ws, <String>['packages/design']), <String>[
        'apps/smriti',
        'packages/feature_x',
      ]);
      expect(directDependents(ws, <String>['packages/feature_x']), isEmpty);
    },
  );

  group('polish --then-verify', () {
    late Fixture f;
    late RecordingShell shell;
    late StepContext ctx;

    setUp(() async {
      f = await Fixture.create();
      shell = RecordingShell(passThrough: (String exe, _) => exe == 'git');
      final Workspace ws = Workspace(
        f.dir.path,
        shell,
        files: const IoFileStore(),
      );
      ctx = await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws));
    });
    tearDown(() => f.dispose());

    Iterable<String> calls(String exe, String first) => <String>[
      for (final (String e, List<Object?> a) in shell.calls)
        if (e == exe && a.isNotEmpty && a.first == first) a.join(' '),
    ];

    test('a clean polish goes straight on to the verify checks, with one '
        'analyzer run', () async {
      final GateResult r = await polish(ctx, thenVerify: true);

      expect(r.gate, 'polish-verify');
      expect(r.ok, isTrue, reason: r.summary);
      expect(calls('dart', 'analyze'), hasLength(1));
      expect(calls('flutter', 'test'), hasLength(1));
    });

    test('with a diagnostic it returns the polish verdict and runs no '
        'verify check', () async {
      shell.on(
        (String e, List<String> a) => e == 'dart' && a.first == 'analyze',
        ProcResult(
          0,
          'INFO|LINT|PREFER_FINAL_LOCALS|${f.dir.path}/packages/demo/lib/'
              'demo.dart|4|12|3|Local variables should be final.',
          '',
        ),
      );

      final GateResult r = await polish(ctx, thenVerify: true);

      expect(r.gate, 'polish');
      expect(r.ok, isFalse);
      expect(r.summary, contains('1 analyzer diagnostic'));
      expect(calls('flutter', 'test'), isEmpty);
    });

    test(
      'a verify failure after a clean polish is the verify verdict',
      () async {
        shell.on(
          (String e, List<String> a) => e == 'flutter',
          ProcResult(
            1,
            <String>[
              '{"type":"suite","suite":{"id":0,"path":"test/a_test.dart"}}',
              '{"type":"testStart","test":{"id":1,"name":"adds","suiteID":0}}',
              '{"type":"testDone","testID":1,"result":"failure"}',
            ].join('\n'),
            '',
          ),
        );

        final GateResult r = await polish(ctx, thenVerify: true);

        expect(r.gate, 'polish-verify');
        expect(r.ok, isFalse);
        expect(r.summary, contains('fail'));
      },
    );

    int callIndex(bool Function(List<String>) matches) =>
        shell.calls.indexWhere(
          ((String, List<dynamic>) c) =>
              c.$1 == 'dart' && matches(c.$2.cast<String>()),
        );

    test('polish runs agents-sync before the custom lint', () async {
      await polish(ctx, thenVerify: true);

      final int sync = callIndex(
        (List<String> a) =>
            a.join(' ') == 'run tool/ws_runner/bin/ws.dart agents-sync',
      );
      final int lint = callIndex(
        (List<String> a) =>
            a.take(3).join(' ') == 'run tool/ws_runner/bin/ws.dart lint',
      );
      expect(sync, isNonNegative);
      expect(lint, greaterThan(sync));
    });

    test('a failing agents-sync fails polish and its output joins the custom '
        'lint list, with no verify run', () async {
      shell.on(
        (String e, List<String> a) =>
            e == 'dart' &&
            a.join(' ') == 'run tool/ws_runner/bin/ws.dart agents-sync',
        const ProcResult(
          1,
          'packages/demo/AGENTS.md: missing generated:deps block',
          '',
        ),
      );

      final GateResult r = await polish(ctx, thenVerify: true);

      expect(r.gate, 'polish');
      expect(r.ok, isFalse);
      expect(
        r.data['custom_lint'],
        contains('packages/demo/AGENTS.md: missing generated:deps block'),
      );
      expect(calls('flutter', 'test'), isEmpty);
    });

    test(
      'polish --verify reports agents-sync drift like polish does',
      () async {
        await polish(ctx);
        shell.on(
          (String e, List<String> a) =>
              e == 'dart' &&
              a.join(' ') == 'run tool/ws_runner/bin/ws.dart agents-sync',
          const ProcResult(
            1,
            'packages/demo/AGENTS.md: missing generated:deps block',
            '',
          ),
        );

        final GateResult r = await polishVerify(ctx);

        expect(r.gate, 'polish-verify');
        expect(r.ok, isFalse);
        expect(
          r.data['custom_lint'],
          contains('packages/demo/AGENTS.md: missing generated:deps block'),
        );
      },
    );

    test('without the flag polish stops after its own verdict', () async {
      final GateResult r = await polish(ctx);

      expect(r.gate, 'polish');
      expect(calls('flutter', 'test'), isEmpty);
    });

    test('runs the custom rules over the step packages and returns the '
        'polish verdict with their violations', () async {
      shell.on(
        (String e, List<String> a) =>
            e == 'dart' &&
            a.take(3).join(' ') == 'run tool/ws_runner/bin/ws.dart lint',
        const ProcResult(
          1,
          '1 custom lint violation(s); fix each as its guide says:\n'
              '- packages/demo/lib/demo.dart:1 smriti/clock: raw clock (g)\n',
          '',
        ),
      );

      final GateResult r = await polish(ctx, thenVerify: true);

      expect(calls('dart', 'run').last, endsWith('lint --file packages/demo'));
      expect(r.gate, 'polish');
      expect(r.ok, isFalse);
      expect(r.summary, startsWith('1 custom lint violation(s)'));
      expect(r.summary, contains('smriti/clock packages/demo/lib/demo.dart:1'));
      expect(r.data['custom_lint'], <String>[
        'packages/demo/lib/demo.dart:1 smriti/clock: raw clock (g)',
      ]);
      expect(calls('flutter', 'test'), isEmpty);
    });

    test('the summary names each rule id with its file:line and caps the '
        'list with a +N more tail', () async {
      shell.on(
        (String e, List<String> a) =>
            e == 'dart' &&
            a.take(3).join(' ') == 'run tool/ws_runner/bin/ws.dart lint',
        ProcResult(
          1,
          <String>[
            '30 custom lint violation(s); fix each as its guide says:',
            for (int i = 1; i <= 30; i++)
              '- packages/demo/test/a${i}_test.dart:$i smriti/test-mirror: no mirror (docs/guides/testing.md#Layout)',
          ].join('\n'),
          '',
        ),
      );

      final GateResult r = await polish(ctx, thenVerify: true);

      expect(r.ok, isFalse);
      expect(
        r.summary,
        contains('smriti/test-mirror packages/demo/test/a1_test.dart:1'),
      );
      expect(r.summary, matches(RegExp(r'\+\d+ more')));
      expect(r.summary, isNot(contains('a30_test.dart')));
      expect(r.summary.length, lessThan(1200));
    });

    test('the summary names the analyzer code with its file:line', () async {
      shell.on(
        (String e, List<String> a) => e == 'dart' && a.first == 'analyze',
        ProcResult(
          0,
          'INFO|LINT|PREFER_FINAL_LOCALS|${f.dir.path}/packages/demo/lib/'
              'demo.dart|4|12|3|Local variables should be final.',
          '',
        ),
      );

      final GateResult r = await polish(ctx, thenVerify: true);

      expect(r.summary, contains('prefer_final_locals'));
      expect(r.summary, contains('packages/demo/lib/demo.dart:4'));
    });

    test('clean polish-verify data keys: diagnostics, '
        'boundary_violations, custom_lint, failing_tests (A6)', () async {
      final GateResult r = await polish(ctx, thenVerify: true);

      expect(r.gate, 'polish-verify');
      expect(r.data.keys.toList(), <String>[
        'diagnostics',
        'boundary_violations',
        'custom_lint',
        'failing_tests',
      ]);
      final String json = jsonEncode(r.toJson());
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
      final String dir = flutter ? 'packages/demo' : 'tool/agentctl';
      if (!flutter) {
        f
          ..write(
            'tool/agentctl/pubspec.yaml',
            'name: agentctl\nversion: 0.1.0\ndev_dependencies:\n  test: any\n',
          )
          ..write('tool/agentctl/lib/a.dart', 'int a() => 1;\n')
          ..write('tool/agentctl/test/named_test.dart', '// named\n')
          ..write('tool/agentctl/test/untouched_test.dart', '// untouched\n')
          ..write('tool/agentctl/test/touched_test.dart', '// touched\n');
      } else {
        f
          ..write('packages/demo/test/touched_test.dart', '// touched\n')
          ..write('packages/demo/test/untouched_test.dart', '// untouched\n');
      }
      f.write(
        'docs/specs/topic/chains/01-first/01-03-c.md',
        stepFile2(
          id: '01-03',
          fields: <String, String>{
            'packages': '[$dir]',
            'files': '[$dir/lib/${flutter ? 'demo' : 'a'}.dart]',
            'tests': '\n  - file: $dir/test/named_test.dart\n    cases: ["x"]',
          },
        ),
      );
      await f.git(<String>['add', '.']);
      await f.git(<String>['commit', '-q', '-m', 'base']);
      f.write('$dir/test/touched_test.dart', '// touched, changed\n');
      shell = RecordingShell(passThrough: (String exe, _) => exe == 'git');
      final Workspace ws = Workspace(
        f.dir.path,
        shell,
        files: const IoFileStore(),
      );
      ctx = await StepContext.load(ws, 'topic', '01-03', git: gitFor(ws));
    }

    tearDown(() => f.dispose());

    Iterable<List<String>> runs(String exe) => <List<String>>[
      for (final (String e, List<Object?> a) in shell.calls)
        if (e == exe && a.isNotEmpty && a.first == 'test') a.cast<String>(),
    ];

    test('polish verify in tool/agentctl runs only the named and touched '
        'test files (A19)', () async {
      await setUpPackage(flutter: false);
      final GateResult r = await polish(ctx, thenVerify: true);

      expect(r.ok, isTrue, reason: r.summary);
      expect(
        shell.calls.where(((String, List<dynamic>) c) => c.$1 == 'flutter'),
        isEmpty,
      );
      final List<String> run = runs('dart').single;
      expect(run.sublist(run.indexOf('60s') + 1), <String>[
        'test/named_test.dart',
        'test/touched_test.dart',
      ]);
      expect(
        shell.cwds[shell.calls.indexWhere(
          ((String, List<dynamic>) c) => c.$2.first == 'test',
        )],
        endsWith('tool/agentctl'),
      );
    });

    test(
      'polish verify in tool/agentctl fails on an analyzer info (A19)',
      () async {
        await setUpPackage(flutter: false);
        shell.on(
          (String e, List<String> a) => e == 'dart' && a.first == 'analyze',
          ProcResult(
            0,
            'INFO|LINT|PREFER_FINAL_LOCALS|${f.dir.path}/tool/agentctl/lib/'
                'a.dart|4|12|3|Local variables should be final.',
            '',
          ),
        );

        final GateResult r = await polish(ctx, thenVerify: true);

        expect(r.ok, isFalse);
        expect(r.summary, contains('1 analyzer diagnostic'));
        expect(runs('dart'), isEmpty);
      },
    );

    test('(guard) polish verify in a Flutter package still runs the whole '
        'package (A28)', () async {
      await setUpPackage(flutter: true);

      final GateResult r = await polish(ctx, thenVerify: true);

      expect(r.ok, isTrue, reason: r.summary);
      expect(runs('flutter').single, <String>[
        'test',
        '--no-pub',
        '--reporter',
        'json',
        '--timeout',
        '60s',
      ]);
      expect(
        shell.calls.where(
          ((String, List<dynamic>) c) => c.$2.contains(_kBoundaryScript),
        ),
        hasLength(1),
      );
    });

    test(
      'polish runs the import-boundary script for tool/agentctl (A1)',
      () async {
        await setUpPackage(flutter: false);

        await polish(ctx, thenVerify: true);

        final Iterable<(String, List<dynamic>)> calls = shell.calls.where(
          ((String, List<dynamic>) c) => c.$2.contains(_kBoundaryScript),
        );
        expect(calls, hasLength(1));
        expect(calls.single.$2, contains('tool/agentctl'));
      },
    );
  });
}
