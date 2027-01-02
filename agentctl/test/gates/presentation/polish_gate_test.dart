import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/polish_gate.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/io_shell.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/host_profiles.dart';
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

  group('snapshotRegressions outcomes', () {
    test('lists removals before additions, one line each', () {
      final List<String> out = snapshotRegressions(
        <String, Map<String, Object?>>{
          'a_test.dart': _snap(<String>['test: x', 'test: y'], 3),
        },
        <String, Map<String, Object?>>{
          'a_test.dart': _snap(<String>['test: x', 'test: z'], 3),
        },
      );
      expect(out, <String>[
        'a_test.dart: removed/renamed test: y',
        'a_test.dart: added test: z',
      ]);
    });

    test('an excused removal is not reported but an unexcused one is, and an '
        'assertion drop with an excused removal is not reported', () {
      final List<String> out = snapshotRegressions(
        <String, Map<String, Object?>>{
          'a_test.dart': _snap(<String>['test: x', 'test: y', 'test: z'], 3),
        },
        <String, Map<String, Object?>>{
          'a_test.dart': _snap(<String>['test: x'], 2),
        },
        allowRemoved: <String>{'y'},
      );
      expect(out, <String>['a_test.dart: removed/renamed test: z']);
    });

    test('a file named in allowRemoved excuses its assertion drop', () {
      expect(
        snapshotRegressions(
          <String, Map<String, Object?>>{
            'a_test.dart': _snap(<String>['test: x'], 3),
          },
          <String, Map<String, Object?>>{
            'a_test.dart': _snap(<String>['test: x'], 1),
          },
          allowRemoved: <String>{'a_test.dart'},
        ),
        isEmpty,
      );
    });

    test('allowAdditions admits an added test and a new file', () {
      expect(
        snapshotRegressions(
          <String, Map<String, Object?>>{
            'a_test.dart': _snap(<String>['test: x'], 1),
          },
          <String, Map<String, Object?>>{
            'a_test.dart': _snap(<String>['test: x', 'test: y'], 1),
            'c_test.dart': _snap(<String>['test: z'], 0),
          },
          allowAdditions: true,
        ),
        isEmpty,
      );
    });

    test('a name without .dart does not excuse a deleted file', () {
      expect(
        snapshotRegressions(
          <String, Map<String, Object?>>{
            'b_test.dart': _snap(<String>['test: z'], 1),
          },
          <String, Map<String, Object?>>{},
          allowRemoved: <String>{'b_test'},
        ),
        <String>['b_test.dart was deleted'],
      );
    });
  });

  group('Diagnostic.parse edges', () {
    test('keeps a path outside the root whole and the pipes in a message', () {
      final Diagnostic? d = Diagnostic.parse(
        'ERROR|COMPILE_TIME_ERROR|X|/elsewhere/a.dart|2|1|1|bad|value',
        '/r',
      );
      expect('$d', 'error x /elsewhere/a.dart:2 bad|value');
    });

    test('reads a non-numeric line as 0 and drops short or unknown lines', () {
      expect(
        '${Diagnostic.parse('INFO|LINT|CODE_A|/r/a.dart|n/a|1|1|msg', '/r')}',
        'info code_a a.dart:0 msg',
      );
      expect(Diagnostic.parse('ERROR|A|B|/r/a.dart|1|1|1', '/r'), isNull);
      expect(Diagnostic.parse('HINT|A|B|/r/a.dart|1|1|1|msg', '/r'), isNull);
    });
  });

  group('analyze', () {
    test('runs dart analyze per directory and keeps diagnostics in directory '
        'order', () async {
      final RecordingShell shell = RecordingShell()
        ..onEach(
          (String e, List<String> a) => e == 'dart' && a.first == 'analyze',
          <ProcResult>[
            const ProcResult(
              0,
              'Analyzing a...\n'
                  'ERROR|COMPILE_TIME_ERROR|UNDEFINED_NAME|/r/packages/a/lib/x.dart|3|5|1|Undefined name.',
              '',
            ),
            const ProcResult(
              0,
              'WARNING|LINT|UNUSED_IMPORT|/r/packages/b/lib/y.dart|1|8|6|Unused import.',
              '',
            ),
          ],
        );
      final List<Diagnostic> out = await analyze(
        Workspace('/r', shell, files: const IoFileStore()),
        <String>['packages/a', 'packages/b'],
      );
      expect(out.map((Diagnostic d) => '$d').toList(), <String>[
        'error undefined_name packages/a/lib/x.dart:3 Undefined name.',
        'warning unused_import packages/b/lib/y.dart:1 Unused import.',
      ]);
      expect(
        shell.calls.map(((String, List<dynamic>) c) => c.$2).toList(),
        <List<dynamic>>[
          <String>['analyze', '--format=machine', '.'],
          <String>['analyze', '--format=machine', '.'],
        ],
      );
    });
  });

  group('testSnapshot', () {
    late Fixture f;
    setUp(() async => f = await Fixture.create());
    tearDown(() => f.dispose());

    test(
      'keys each test file by path, with its declarations and assertions',
      () {
        f
          ..write(
            'packages/snap/test/a_test.dart',
            "void main() {\n  test('adds', () {\n    expect(1, 1);\n    expect(2, 2);\n  });\n"
                "  group('math', () {\n    test('subs', () {\n      expect(3, 3);\n    });\n  });\n}\n",
          )
          ..write(
            'packages/snap/integration_test/b_test.dart',
            'void main() {}\n',
          )
          ..write('packages/snap/test/notes.txt', "test('not dart', () {});\n")
          ..write('packages/snap/test/gen.g.dart', "test('gen', () {});\n")
          ..write('packages/snap/lib/c.dart', "test('lib', () {});\n");
        expect(
          testSnapshot(f.ws, <String>['packages/snap']),
          <String, Map<String, Object>>{
            'packages/snap/test/a_test.dart': <String, Object>{
              'tests': <String>['test: adds', 'group: math', 'test: subs'],
              'assertions': 3,
            },
            'packages/snap/integration_test/b_test.dart': <String, Object>{
              'tests': <String>[],
              'assertions': 0,
            },
          },
        );
      },
    );

    test('is empty for a package with no test directories', () {
      f.write('packages/snap/lib/c.dart', 'void main() {}\n');
      expect(
        testSnapshot(f.ws, <String>['packages/snap']),
        <String, Map<String, Object>>{},
      );
    });

    test('reads every listed package and nothing for an empty list', () {
      f
        ..write(
          'packages/one/test/a_test.dart',
          "void main() {\n  test('one', () {});\n}\n",
        )
        ..write(
          'packages/two/test/b_test.dart',
          "void main() {\n  test('two', () {\n    expect(1, 1);\n  });\n}\n",
        );
      expect(
        testSnapshot(f.ws, <String>['packages/one', 'packages/two']),
        <String, Map<String, Object>>{
          'packages/one/test/a_test.dart': <String, Object>{
            'tests': <String>['test: one'],
            'assertions': 0,
          },
          'packages/two/test/b_test.dart': <String, Object>{
            'tests': <String>['test: two'],
            'assertions': 1,
          },
        },
      );
      expect(testSnapshot(f.ws, <String>[]), isEmpty);
    });
  });

  test('directDependents skips listed packages, plain files and directories '
      'without a pubspec', () {
    final Directory dir = Directory.systemTemp.createTempSync('dependents_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final Workspace ws =
        Workspace(dir.path, const IoShell(), files: const IoFileStore())
          ..write('packages/core/pubspec.yaml', 'name: core\n')
          ..write(
            'packages/design/pubspec.yaml',
            'name: design\ndependencies:\n  core: any\n',
          )
          ..write('packages/README.md', 'notes\n')
          ..write(
            'apps/smriti/pubspec.yaml',
            'name: smriti\ndependencies:\n  design: any\n',
          );
    Directory('${dir.path}/packages/empty').createSync(recursive: true);
    expect(directDependents(ws, <String>['packages/core']), <String>[
      'packages/design',
    ]);
    expect(
      directDependents(ws, <String>['packages/core', 'packages/design']),
      <String>['apps/smriti'],
    );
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

    test('polish skips agents-sync on a host that configures none', () async {
      useProfile(const HostProfile(syncsAgentDocs: false));

      await polish(ctx, thenVerify: true);

      expect(callIndex((List<String> a) => a.contains('agents-sync')), -1);
      expect(callIndex((List<String> a) => a.contains('lint')), isNonNegative);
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

  group('polishVerify', () {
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

    bool isFlutterTest(String e, List<String> a) =>
        e == 'flutter' && a.first == 'test';

    test('throws a GateError when polish wrote no snapshot', () async {
      await expectLater(
        polishVerify(ctx),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            'no snapshot — run polish first',
          ),
        ),
      );
    });

    test(
      'an ignore comment added since the base is the only problem',
      () async {
        await polish(ctx);
        f.write(
          'packages/demo/lib/demo.dart',
          'int answer() => 0; // ignore: unused_element\n',
        );

        final GateResult r = await polishVerify(ctx);

        expect(r.ok, isFalse);
        expect(
          r.summary,
          'new ignore comments: int answer() => 0; // ignore: unused_element',
        );
      },
    );

    test('a format check that fails is reported as unformatted', () async {
      await polish(ctx);
      shell.on(
        (String e, List<String> a) =>
            e == 'dart' && a.contains('--set-exit-if-changed'),
        const ProcResult(1, 'packages/demo/lib/demo.dart\n', ''),
      );

      final GateResult r = await polishVerify(ctx);

      expect(r.ok, isFalse);
      expect(r.summary, startsWith('unformatted: packages/demo/lib/demo.dart'));
    });

    test('a failing test is listed by package and name, and its output is '
        'kept', () async {
      await polish(ctx);
      shell.on(
        isFlutterTest,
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

      final GateResult r = await polishVerify(ctx);

      expect(r.ok, isFalse);
      expect(r.summary, '1 test(s) fail in the step packages');
      expect(r.data['failing_tests'], <String>['packages/demo: adds']);
      expect(r.details.containsKey('packages/demo.output'), isTrue);
    });

    test(
      'a package whose tests do not load is reported as not compiling',
      () async {
        await polish(ctx);
        shell.on(
          isFlutterTest,
          const ProcResult(
            1,
            '{"type":"testStart","test":{"id":1,"name":"loading test/a_test.dart","suiteID":0}}\n'
                '{"type":"testDone","testID":1,"result":"error"}',
            '',
          ),
        );

        final GateResult r = await polishVerify(ctx);

        expect(r.ok, isFalse);
        expect(r.summary, '1 test(s) fail in the step packages');
        expect(r.data['failing_tests'], <String>[
          'packages/demo: does not compile',
        ]);
      },
    );

    test('an error in a dependent package fails verify and a warning does '
        'not', () async {
      f.write(
        'packages/other/pubspec.yaml',
        'name: other\ndependencies:\n  demo: any\n',
      );
      await polish(ctx);
      shell.on(
        (String e, List<String> a) => e == 'dart' && a.first == 'analyze',
        ProcResult(
          0,
          <String>[
            'WARNING|LINT|UNUSED_IMPORT|${f.dir.path}/packages/other/lib/o.dart|1|8|6|Unused import.',
            'ERROR|COMPILE_TIME_ERROR|UNDEFINED_IDENTIFIER|${f.dir.path}/packages/other/lib/o.dart|2|5|1|Undefined name x.',
          ].join('\n'),
          '',
        ),
      );

      final GateResult r = await polishVerify(
        ctx,
        lint: LintResult(<Diagnostic>[], <String>[]),
      );

      expect(r.ok, isFalse);
      expect(r.summary, '1 error(s) in dependent packages');
      expect(r.data['dependent_errors'], <String>[
        'error undefined_identifier packages/other/lib/o.dart:2 Undefined name x.',
      ]);
    });
  });
}
