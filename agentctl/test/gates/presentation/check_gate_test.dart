import 'dart:io';

import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/check_gate.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/repositories/io_config_files.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/flutter_shell.dart';

const String _kTest = '''

void main() {
  test('answers 42', () {
    expect(answer(), 42);
  });
}
''';

void main() {
  late Fixture f;
  setUp(() async {
    f = (await Fixture.create())
      ..write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile(id: '01-01', extra: 'forbid: ["print\\\\("]\n'),
      );
    await f.git(<String>['commit', '-qam', 'forbid']);
  });
  tearDown(() => f.dispose());

  Future<void> commitRed() async {
    f.write('packages/demo/test/answer_01_01_test.dart', _kTest);
    await f.git(<String>['add', '.']);
    await f.git(<String>[
      'commit',
      '-q',
      '-m',
      'red\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: red',
    ]);
  }

  Future<StepContext> ctx() =>
      StepContext.load(f.ws, 'topic', '01-01', git: gitFor(f.ws));

  test('passes when cases exist, scope holds and tests are intact', () async {
    await commitRed();
    f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
    final GateResult r = await check(
      await ctx(),
      configFiles: IoConfigFiles(f.ws.files),
    );
    expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
  });

  group('what check judges', () {
    Future<void> humanCommit() async {
      f
        ..write('tool/x', 'a human fixed the tooling\n')
        ..write('docs/y.md', 'a human fixed a doc\n');
      await f.git(<String>['add', '.']);
      await f.git(<String>[
        'commit',
        '-q',
        '-m',
        'fix by hand\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: human',
      ]);
    }

    test(
      "a human fix commit to tool/ and docs/ is not the step's change",
      () async {
        await commitRed();
        await humanCommit();
        f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
        final GateResult r = await check(
          await ctx(),
          configFiles: IoConfigFiles(f.ws.files),
        );
        expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
        expect(r.data['outside_packages'], isEmpty);
      },
    );

    test('a test a human commit changed after red is no drift', () async {
      await commitRed();
      f.write(
        'packages/demo/test/answer_01_01_test.dart',
        _kTest.replaceFirst(
          '}\n',
          "  test('is an int', () => expect(answer(), isA<int>()));\n}\n",
        ),
      );
      await f.git(<String>['add', '.']);
      await f.git(<String>[
        'commit',
        '-q',
        '-m',
        'fix the test by hand\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: human',
      ]);
      f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
      final GateResult r = await check(
        await ctx(),
        configFiles: IoConfigFiles(f.ws.files),
      );
      expect(r.data['test_drift'], isEmpty);
    });

    test("an agent commit outside the step's packages still counts", () async {
      await commitRed();
      f.write('apps/smriti/lib/x.dart', 'void x() {}\n');
      await f.git(<String>['add', '.']);
      await f.git(<String>[
        'commit',
        '-q',
        '-m',
        'green\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: green',
      ]);
      final GateResult r = await check(
        await ctx(),
        configFiles: IoConfigFiles(f.ws.files),
      );
      expect(r.data['outside_packages'], <String>['A apps/smriti/lib/x.dart']);
    });

    test("an uncommitted change to a protected path is a human's", () async {
      await commitRed();
      f
        ..write('tool/x', 'edited\n')
        ..write('docs/specs/topic/requirements.md', 'edited\n');
      final GateResult r = await check(
        await ctx(),
        configFiles: IoConfigFiles(f.ws.files),
      );
      expect(r.data['outside_packages'], isEmpty);
    });

    test('an untracked file at the root is a sandbox placeholder; one under '
        'another package is a change', () async {
      await commitRed();
      f
        ..write('.bashrc', '')
        ..write('.claude/settings.json', '{}')
        ..write('packages/other/lib/x.dart', 'void x() {}\n');
      final GateResult r = await check(
        await ctx(),
        configFiles: IoConfigFiles(f.ws.files),
      );
      expect(r.data['outside_packages'], <String>[
        'A packages/other/lib/x.dart',
      ]);
    });
  });

  group('forbid', () {
    const String colors = 'Colors.red';
    const String pattern = r'Colors\\.\\w+';

    Future<void> step({String forbid = '', String forbidTests = ''}) async {
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile(
          id: '01-01',
          extra: <String>[
            if (forbid.isNotEmpty) 'forbid: ["$forbid"]\n',
            if (forbidTests.isNotEmpty) 'forbid_tests: ["$forbidTests"]\n',
          ].join(),
        ),
      );
      await f.git(<String>['commit', '-qam', 'forbid']);
      f.write(
        'packages/demo/test/answer_01_01_test.dart',
        _kTest.replaceFirst('answers 42', 'answers 42 $colors'),
      );
      await f.git(<String>['add', '.']);
      await f.git(<String>[
        'commit',
        '-q',
        '-m',
        'red\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: red',
      ]);
      f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
    }

    test('a pattern that only a test file matches passes', () async {
      await step(forbid: pattern);
      final GateResult r = await check(
        await ctx(),
        configFiles: IoConfigFiles(f.ws.files),
      );
      expect(r.data['forbidden'], isEmpty, reason: '${r.data}');
    });

    test('the same pattern in forbid_tests fails', () async {
      await step(forbidTests: pattern);
      final GateResult r = await check(
        await ctx(),
        configFiles: IoConfigFiles(f.ws.files),
      );
      expect(r.ok, isFalse);
      expect(r.data['forbidden'], <Matcher>[contains('Colors')]);
    });

    test('a pattern that a lib/ line matches fails', () async {
      await step(forbid: pattern);
      f.write('packages/demo/lib/demo.dart', 'final c = Colors.blue;\n');
      final GateResult r = await check(
        await ctx(),
        configFiles: IoConfigFiles(f.ws.files),
      );
      expect(r.data['forbidden'], <Matcher>[contains('Colors.blue')]);
    });

    test('forbid_tests also holds in lib/', () async {
      await step(forbidTests: pattern);
      f.write('packages/demo/lib/demo.dart', 'final c = Colors.blue;\n');
      final GateResult r = await check(
        await ctx(),
        configFiles: IoConfigFiles(f.ws.files),
      );
      expect(r.data['forbidden'], isNotEmpty);
    });

    group('forbid_global', () {
      const String config =
          'forbid_global:\n  - pattern: "Colors\\\\.\\\\w+"\n'
          '    why: use ColorScheme, never Colors\n';

      test(
        'a pattern matching an added lib/ line fails check with its why',
        () async {
          await step();
          f
            ..write('tool/agentctl/config.yaml', config)
            ..write('packages/demo/lib/demo.dart', 'final c = Colors.blue;\n');
          final GateResult r = await check(
            await ctx(),
            configFiles: IoConfigFiles(f.ws.files),
          );
          expect(r.ok, isFalse);
          expect(r.summary, contains('forbid pattern'));
          expect(r.data['forbidden'], <Matcher>[
            allOf(contains('Colors.blue'), contains('use ColorScheme')),
          ]);
        },
      );

      test('it does not match test files', () async {
        await step();
        f.write('tool/agentctl/config.yaml', config);
        final GateResult r = await check(
          await ctx(),
          configFiles: IoConfigFiles(f.ws.files),
        );
        expect(r.data['forbidden'], isEmpty, reason: '${r.data}');
      });

      test('an empty or absent list changes nothing', () async {
        await step();
        f.write('packages/demo/lib/demo.dart', 'final c = Colors.blue;\n');
        expect(
          (await check(
            await ctx(),
            configFiles: IoConfigFiles(f.ws.files),
          )).data['forbidden'],
          isEmpty,
        );
        f.write('tool/agentctl/config.yaml', 'forbid_global: []\n');
        expect(
          (await check(
            await ctx(),
            configFiles: IoConfigFiles(f.ws.files),
          )).data['forbidden'],
          isEmpty,
        );
      });
    });

    test('generated lib/ files are never matched', () async {
      await step(forbid: pattern);
      f.write('packages/demo/lib/demo.g.dart', 'final c = Colors.blue;\n');
      final GateResult r = await check(
        await ctx(),
        configFiles: IoConfigFiles(f.ws.files),
      );
      expect(r.data['forbidden'], isEmpty);
    });
  });

  test('finds a case whose name the formatter split in two', () async {
    f.write(
      'packages/demo/test/answer_01_01_test.dart',
      _kTest.replaceFirst("'answers 42'", "'answers '\n      '42'"),
    );
    await f.git(<String>['add', '.']);
    await f.git(<String>[
      'commit',
      '-q',
      '-m',
      'red\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: red',
    ]);
    final GateResult r = await check(
      await ctx(),
      configFiles: IoConfigFiles(f.ws.files),
    );
    expect(r.data['missing_cases'], isEmpty);
  });

  test(
    'reports a missing case, out-of-scope files, forbid hits and drift',
    () async {
      await commitRed();
      f
        ..write(
          'packages/demo/lib/demo.dart',
          'int answer() { print("x"); return 42; }\n',
        )
        ..write('apps/smriti/lib/x.dart', 'void x() {}\n')
        ..write(
          'packages/demo/test/answer_01_01_test.dart',
          _kTest
              .replaceFirst('answers 42', 'answers something')
              .replaceFirst('expect(answer(), 42);', ''),
        );
      final Workspace ws = Workspace(
        f.dir.path,
        FlutterShell(<String>['answers something']),
        files: const IoFileStore(),
      );
      final GateResult r = await check(
        await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)),
        configFiles: IoConfigFiles(ws.files),
      );
      expect(r.ok, isFalse);
      expect(r.data['missing_cases'], <Matcher>[contains('"answers 42"')]);
      expect(r.data['outside_packages'], <String>['A apps/smriti/lib/x.dart']);
      expect(r.data['forbidden'], <Matcher>[contains('print')]);
      expect(r.data['test_drift'], isNotEmpty);
    },
  );

  test('a step that lists files: may change only those lib/ files, plus '
      'the barrel and generated output', () async {
    await commitRed();
    f
      ..write('packages/demo/lib/demo.dart', 'int answer() => 42;\n')
      ..write('packages/demo/lib/src/extra.dart', 'void extra() {}\n')
      ..write('packages/demo/lib/src/extra.g.dart', '// generated\n')
      ..write('packages/demo/lib/l10n/app_en.arb', '{}\n')
      ..write(
        'packages/demo/pubspec.yaml',
        'name: demo\nversion: 0.1.1\n$kFlutterPackageDeps',
      );
    final GateResult r = await check(
      await ctx(),
      configFiles: IoConfigFiles(f.ws.files),
    );
    expect(r.ok, isFalse);
    expect(r.data['outside_files'], <String>[
      'A packages/demo/lib/src/extra.dart',
    ]);
    expect(r.summary, contains('lib/ files outside files:'));
  });

  test('a step without files: is not held to a file list', () async {
    f.write(
      'docs/specs/topic/chains/01-first/01-01-a.md',
      stepFile2(fields: <String, String>{'files': ''}),
    );
    await f.git(<String>['commit', '-qam', 'no files']);
    await commitRed();
    f.write('packages/demo/lib/src/extra.dart', 'void extra() {}\n');
    final GateResult r = await check(
      await ctx(),
      configFiles: IoConfigFiles(f.ws.files),
    );
    expect(r.data['outside_files'], isEmpty);
  });

  group('pubspec files', () {
    const String demoPubspec = 'packages/demo/pubspec.yaml';
    const String edited = 'name: demo\nversion: 0.1.1\n$kFlutterPackageDeps';

    Future<void> commitPubspecEdit(String phase) async {
      await commitRed();
      f.write(demoPubspec, edited);
      await f.git(<String>['add', '.']);
      await f.git(<String>[
        'commit',
        '-q',
        '-m',
        'pubspec\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: $phase',
      ]);
    }

    Future<GateResult> run() async =>
        check(await ctx(), configFiles: IoConfigFiles(f.ws.files));

    test("reports a package pubspec.yaml the step's agents changed as "
        'pubspec_edits (A9)', () async {
      await commitRed();
      f.write(demoPubspec, edited);
      final GateResult r = await run();
      expect(
        r.data,
        containsPair(
          'pubspec_edits',
          predicate<Object?>(
            (Object? v) =>
                v is List &&
                v.length == 1 &&
                v.single.toString().endsWith(demoPubspec),
            'one change to $demoPubspec',
          ),
        ),
      );
      expect(r.ok, isFalse);
      expect(r.summary, contains('pubspec files changed by agents'));
    });

    test('does not report a pubspec changed by a deps or a human commit '
        '(A9)', () async {
      await commitPubspecEdit('deps');
      expect((await run()).data, containsPair('pubspec_edits', isEmpty));
      await f.git(<String>['reset', '-q', '--hard', 'HEAD~2']);
      await commitPubspecEdit('human');
      expect((await run()).data, containsPair('pubspec_edits', isEmpty));
    });

    test('does not report pubspec.lock (A9)', () async {
      await commitRed();
      f.write('pubspec.lock', '# changed\n');
      expect((await run()).data, containsPair('pubspec_edits', isEmpty));
    });
  });

  group('a tool/agentctl step under self hosting', () {
    const String lib = 'tool/agentctl/lib/src/a.dart';
    const String config = 'tool/agentctl/config.yaml';

    Future<void> agentctlStep({
      List<String> files = const <String>[lib],
      String forbid = '',
    }) async {
      f
        ..write(
          'docs/specs/topic/requirements.md',
          '---\nstatus: Draft\nself_hosting: true\n---\n# Topic\n',
        )
        ..write(
          'tool/agentctl/pubspec.yaml',
          'name: agentctl\nversion: 0.1.0\n',
        )
        ..write(lib, 'int a() => 1;\n')
        ..write(
          'docs/specs/topic/chains/01-first/01-01-a.md',
          stepFile2(
            fields: <String, String>{
              'packages': '[tool/agentctl]',
              'tdd': 'none',
              'files': '[${files.join(', ')}]',
              'tests': '',
              'stubs': '',
              if (forbid.isNotEmpty) 'forbid': '["$forbid"]',
            },
          ),
        );
      await f.git(<String>['add', '.']);
      await f.git(<String>['commit', '-q', '-m', 'agentctl step']);
      f.write(lib, 'int a() => 2;\n');
    }

    test('reports a pubspec_overrides.yaml, and tool/agentctl/pubspec.yaml '
        'under self hosting (A9)', () async {
      await agentctlStep();
      f
        ..write(
          'tool/agentctl/pubspec.yaml',
          'name: agentctl\nversion: 0.1.1\n',
        )
        ..write(
          'packages/demo/pubspec_overrides.yaml',
          'dependency_overrides:\n',
        );
      final GateResult r = await check(
        await ctx(),
        configFiles: IoConfigFiles(f.ws.files),
      );
      final Object? edits = r.data['pubspec_edits'];
      expect(
        edits is List
            ? <String>[for (final dynamic e in edits) e.toString()]
            : edits,
        unorderedMatches(<dynamic>[
          endsWith('tool/agentctl/pubspec.yaml'),
          endsWith('packages/demo/pubspec_overrides.yaml'),
        ]),
      );
    });

    test('check fails a tool/agentctl step whose agent changed an unlisted '
        'config.yaml (A14)', () async {
      await agentctlStep();
      f.write(config, 'budgets: {}\n');
      final GateResult r = await check(
        await ctx(),
        configFiles: IoConfigFiles(f.ws.files),
      );
      expect(r.ok, isFalse);
      expect(r.data['outside_files'], <String>['A $config']);
    });

    test('check passes when config.yaml is listed in files (A14)', () async {
      await agentctlStep(files: <String>[lib, config]);
      f.write(config, 'budgets: {}\n');
      final GateResult r = await check(
        await ctx(),
        configFiles: IoConfigFiles(f.ws.files),
      );
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(r.data['outside_files'], isEmpty);
    });

    test('check ignores generated files and pubspec.yaml in tool/agentctl '
        '(A14)', () async {
      await agentctlStep();
      f
        ..write('tool/agentctl/lib/src/a.g.dart', '// generated\n')
        ..write(
          'tool/agentctl/pubspec.yaml',
          'name: agentctl\nversion: 0.1.1\n',
        )
        ..write('tool/agentctl/test/a_test.dart', 'void main() {}\n');
      final GateResult r = await check(
        await ctx(),
        configFiles: IoConfigFiles(f.ws.files),
      );
      expect(r.data['outside_files'], isEmpty, reason: '${r.data}');
    });

    test('a forbid pattern matching a line added to tool/agentctl/hooks fails '
        'check (A31)', () async {
      await agentctlStep(forbid: r'curl\\s');
      f.write('tool/agentctl/hooks/pre_bash.sh', 'curl http://x\n');
      final GateResult r = await check(
        await ctx(),
        configFiles: IoConfigFiles(f.ws.files),
      );
      expect(r.ok, isFalse);
      expect(r.data['forbidden'], <Matcher>[contains('curl http://x')]);
    });

    group('--config', () {
      const String loose = 'forbid_global: []\n';
      const String strict =
          'forbid_global:\n  - pattern: "curl\\\\s"\n    why: no network\n';

      File trusted(String text) {
        final Directory dir = Directory.systemTemp.createTempSync(
          'agentctl_trusted_',
        );
        addTearDown(() => dir.deleteSync(recursive: true));
        return File('${dir.path}/config.yaml')..writeAsStringSync(text);
      }

      test('check with --config reads forbid_global from that file, not the '
          'worktree (A31)', () async {
        await agentctlStep(
          files: <String>[lib, config, 'tool/agentctl/hooks/h.sh'],
        );
        f
          ..write(config, loose)
          ..write('tool/agentctl/hooks/h.sh', 'curl http://x\n');
        final GateResult r = await check(
          await ctx(),
          configFiles: IoConfigFiles(f.ws.files),
          configPath: trusted(strict).path,
          selfHosting: true,
        );
        expect(r.ok, isFalse);
        expect(r.data['forbidden'], <Matcher>[
          allOf(contains('curl http://x'), contains('no network')),
        ]);
      });

      test('check under the flag fails when the --config file is missing '
          '(A31)', () async {
        await agentctlStep();
        for (final String? path in <String?>[
          null,
          '${f.dir.path}/absent.yaml',
        ]) {
          final GateResult r = await check(
            await ctx(),
            configFiles: IoConfigFiles(f.ws.files),
            configPath: path,
            selfHosting: true,
          );
          expect(r.ok, isFalse, reason: 'config: $path');
          expect(r.summary, contains('forbid_global'));
        }
      });

      test('(guard) check without --config reads the worktree config.yaml '
          '(A28)', () async {
        await agentctlStep(
          files: <String>[lib, config, 'tool/agentctl/hooks/h.sh'],
        );
        f
          ..write(config, strict)
          ..write('tool/agentctl/hooks/h.sh', 'curl http://x\n');
        final GateResult r = await check(
          await ctx(),
          configFiles: IoConfigFiles(f.ws.files),
        );
        expect(r.data['forbidden'], <Matcher>[contains('no network')]);
      });
    });

    test('(guard) check still limits a Flutter package step to its listed lib '
        'files', () async {
      await agentctlStep();
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile2(
          fields: <String, String>{'tdd': 'none', 'tests': '', 'stubs': ''},
        ),
      );
      await f.git(<String>['commit', '-qam', 'demo step']);
      f
        ..write('packages/demo/lib/demo.dart', 'int answer() => 42;\n')
        ..write('packages/demo/lib/src/extra.dart', 'void extra() {}\n')
        ..write(config, 'budgets: {}\n');
      final GateResult r = await check(
        await ctx(),
        configFiles: IoConfigFiles(f.ws.files),
      );
      expect(r.data['outside_files'], <String>[
        'A packages/demo/lib/src/extra.dart',
      ]);
    });
  });

  group('a tdd: refactor step', () {
    String suite(Map<String, int> tests) => <String>[
      "import 'package:test/test.dart';",
      'void main() {',
      for (final MapEntry<String, int>(key: String name, value: int asserts)
          in tests.entries) ...<String>[
        "  test('$name', () {",
        for (int i = 0; i < asserts; i++) '    expect(1, 1);',
        '  });',
      ],
      '}',
      '',
    ].join('\n');

    Future<void> refactorStep() async {
      f
        ..write(
          'docs/specs/topic/chains/01-first/01-01-a.md',
          stepFile2(
            fields: <String, String>{
              'tdd': 'refactor',
              'tests': '',
              'stubs': '',
            },
          ),
        )
        ..write(
          'packages/demo/test/answer_test.dart',
          suite(<String, int>{'answers 42': 2, 'answers 43': 1}),
        )
        ..write(
          'packages/demo/test/other_test.dart',
          suite(<String, int>{'unrelated': 1}),
        );
      await f.git(<String>['add', '.']);
      await f.git(<String>['commit', '-q', '-m', 'refactor step']);
      f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
    }

    Future<GateResult> run({FlutterShell? shell}) async {
      final Workspace ws = shell == null
          ? f.ws
          : Workspace(f.dir.path, shell, files: const IoFileStore());
      return check(
        await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)),
        configFiles: IoConfigFiles(ws.files),
      );
    }

    void split() {
      f
        ..delete('packages/demo/test/answer_test.dart')
        ..write(
          'packages/demo/test/a_test.dart',
          suite(<String, int>{'answers 42': 2}),
        )
        ..write(
          'packages/demo/test/b_test.dart',
          suite(<String, int>{'answers 43': 1}),
        );
    }

    test('check on a refactor step passes when every case moved intact '
        '(A25)', () async {
      await refactorStep();
      split();
      final GateResult r = await run(
        shell: FlutterShell(<String>['answers 42', 'answers 43']),
      );
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(r.data['lost_cases'], isEmpty);
      expect(r.data['weakened_tests'], isEmpty);
      expect(r.data['failing_cases'], isEmpty);
    });

    test('check on a refactor step reports a renamed case under lost_cases '
        '(A25)', () async {
      await refactorStep();
      split();
      f.write(
        'packages/demo/test/b_test.dart',
        suite(<String, int>{'answers 43 again': 1}),
      );
      final GateResult r = await run(
        shell: FlutterShell(<String>['answers 42']),
      );
      expect(r.ok, isFalse);
      expect(r.data['lost_cases'], <String>['answers 43']);
      expect(r.summary, contains('lost'));
    });

    test('check on a refactor step reports an emptied test body under '
        'weakened_tests (A29)', () async {
      await refactorStep();
      f.write(
        'packages/demo/test/answer_test.dart',
        suite(<String, int>{'answers 42': 0, 'answers 43': 1}),
      );
      final GateResult r = await run(
        shell: FlutterShell(<String>['answers 42']),
      );
      expect(r.ok, isFalse);
      expect(r.data['lost_cases'], isEmpty);
      expect(r.data['weakened_tests'], <Matcher>[
        allOf(contains('packages/demo'), contains('4'), contains('2')),
      ]);
    });

    test('check on a refactor step reports a failing selected case under '
        'failing_cases (A27)', () async {
      await refactorStep();
      split();
      final GateResult r = await run(
        shell: FlutterShell(
          <String>['answers 42', 'answers 43'],
          failing: true,
          passing: <String>{'answers 43'},
        ),
      );
      expect(r.ok, isFalse);
      expect(r.data['failing_cases'], <Matcher>[contains('answers 42')]);
      expect(r.data['lost_cases'], isEmpty);
    });

    test('check on a refactor step does not run an unrelated test file '
        '(A27)', () async {
      await refactorStep();
      split();
      final FlutterShell shell = FlutterShell(<String>[
        'answers 42',
        'answers 43',
      ]);
      await run(shell: shell);
      final List<String> args = shell.flutterCalls.single;
      expect(args, <String>[
        'test',
        '--no-pub',
        '--reporter',
        'json',
        '--timeout',
        '60s',
        'test/a_test.dart',
        'test/b_test.dart',
      ]);
      expect(args, isNot(contains('test/other_test.dart')));
    });

    test('a changed lib file also selects the test importing it (A27)', () async {
      await refactorStep();
      f.write(
        'packages/demo/test/other_test.dart',
        "import 'package:demo/demo.dart';\n${suite(<String, int>{'unrelated': 1})}",
      );
      await f.git(<String>['commit', '-qam', 'other imports demo']);
      f.write('packages/demo/lib/demo.dart', 'int answer() => 43;\n');
      final FlutterShell shell = FlutterShell(<String>['unrelated']);
      await run(shell: shell);
      expect(shell.flutterCalls.single, contains('test/other_test.dart'));
      expect(
        shell.flutterCalls.single,
        isNot(contains('test/answer_test.dart')),
      );
    });

    test('it needs no red commit and reports no drift (A24)', () async {
      await refactorStep();
      split();
      final GateResult r = await run(
        shell: FlutterShell(<String>['answers 42', 'answers 43']),
      );
      expect(r.data['test_drift'], isEmpty);
    });

    group('an edit outside files: that only changes imports', () {
      const String user = 'packages/demo/lib/src/user.dart';
      const String body = 'int user() => answer();\n';
      const String repointed =
          "import 'package:path/path.dart'\n    show join, basename;\n\n"
          "import '../demo.dart';\n\n";

      Future<List<Object?>> outsideFiles() async {
        final GateResult r = await run(
          shell: FlutterShell(<String>['answers 42', 'answers 43']),
        );
        return r.data['outside_files']! as List<Object?>;
      }

      Future<void> withUser() async {
        await refactorStep();
        f.write(
          user,
          "import 'package:demo/demo.dart';\n"
          "import 'package:path/path.dart'\n    show join, basename;\n\n$body",
        );
        await f.git(<String>['add', '.']);
        await f.git(<String>['commit', '-q', '-m', 'user']);
      }

      test('is not reported when an import is repointed', () async {
        await withUser();
        f.write(user, '$repointed$body');
        expect(await outsideFiles(), isEmpty);
      });

      test(
        'is not reported when a show list is rewrapped over lines',
        () async {
          await withUser();
          f.write(
            user,
            "import 'package:demo/demo.dart';\n"
            "import 'package:path/path.dart'\n    show\n        basename,\n"
            '        join;\n\n$body',
          );
          expect(await outsideFiles(), isEmpty);
        },
      );

      test('is reported with one changed body line', () async {
        await withUser();
        f.write(user, '${repointed}int user() => answer() + 1;\n');
        expect(await outsideFiles(), <String>['M $user']);
      });

      test('is reported for a new or a deleted file', () async {
        await withUser();
        f
          ..delete(user)
          ..write(
            'packages/demo/lib/src/extra.dart',
            "import '../demo.dart';\n",
          );
        expect(
          await outsideFiles(),
          orderedEquals(<dynamic>[
            'D $user',
            'A packages/demo/lib/src/extra.dart',
          ]),
        );
      });

      test('is reported in a step that is not tdd: refactor', () async {
        await withUser();
        f.write(
          'docs/specs/topic/chains/01-first/01-01-a.md',
          stepFile2(
            fields: <String, String>{'tdd': 'none', 'tests': '', 'stubs': ''},
          ),
        );
        await f.git(<String>['commit', '-qam', 'not a refactor']);
        f.write(user, '$repointed$body');
        expect(await outsideFiles(), <String>['M $user']);
      });

      const String partFile = 'packages/demo/lib/src/user_part.dart';
      const String pathImport = "import 'package:path/path.dart';\n\n";

      Future<void> partStep({
        String directive = "part 'user_part.dart';\n",
        bool withPart = true,
      }) async {
        f
          ..write(
            'docs/specs/topic/chains/01-first/01-01-a.md',
            stepFile2(
              fields: <String, String>{
                'files': '[$partFile]',
                'tests': '',
                'stubs': '',
              },
            ),
          )
          ..write(user, '$directive\n$body');
        if (withPart) {
          f.write(partFile, "part of 'user.dart';\n");
        }
        await f.git(<String>['add', '.']);
        await f.git(<String>['commit', '-q', '-m', 'part step']);
      }

      test('an import-only edit of the library of a listed part is not '
          'reported in a strict step (A22)', () async {
        await partStep();
        f.write(user, "${pathImport}part 'user_part.dart';\n\n$body");
        expect(await outsideFiles(), isEmpty);
      });

      test('a body edit of the library of a listed part is reported '
          '(A22)', () async {
        await partStep();
        f.write(
          user,
          "${pathImport}part 'user_part.dart';\n\n"
          'int user() => answer() + 1;\n',
        );
        expect(await outsideFiles(), <String>['M $user']);
      });

      test('an import-only edit of a library none of whose parts is listed '
          'is reported in a strict step (A22)', () async {
        await partStep(directive: "part 'other_part.dart';\n");
        f.write(user, "${pathImport}part 'other_part.dart';\n\n$body");
        expect(await outsideFiles(), <String>['M $user']);
      });

      test('an edit adding imports and the part directive of a new listed '
          'part is not reported (A22)', () async {
        await partStep(directive: '', withPart: false);
        f
          ..write(partFile, "part of 'user.dart';\n")
          ..write(user, "${pathImport}part 'user_part.dart';\n\n$body");
        expect(await outsideFiles(), isEmpty);
      });
    });

    test(
      'lost, weakened and failing cases are reported in that order',
      () async {
        await refactorStep();
        split();
        f
          ..write(
            'packages/demo/test/a_test.dart',
            suite(<String, int>{'answers 42': 1}),
          )
          ..write(
            'packages/demo/test/b_test.dart',
            suite(<String, int>{'answers 43 again': 1}),
          );
        final GateResult r = await run(
          shell: FlutterShell(
            <String>['answers 42', 'answers 43 again'],
            failing: true,
            passing: <String>{'answers 43 again'},
          ),
        );
        expect(r.ok, isFalse);
        expect(
          r.summary,
          '1 test case(s) lost; tests weakened; 1 selected case(s) failing',
        );
        expect(r.data['lost_cases'], <String>['answers 43']);
        expect(r.data['weakened_tests'], <String>[
          'packages/demo: 4 assertions before, 3 now',
        ]);
        expect(r.data['failing_cases'], <String>[
          'test/answer_01_01_test.dart: answers 42',
        ]);
      },
    );

    test('a step that is not a refactor gives no lost, weakened or failing '
        'cases', () async {
      await refactorStep();
      split();
      f
        ..write(
          'packages/demo/test/a_test.dart',
          suite(<String, int>{'answers 42': 1}),
        )
        ..write(
          'packages/demo/test/b_test.dart',
          suite(<String, int>{'answers 43 again': 1}),
        )
        ..write(
          'docs/specs/topic/chains/01-first/01-01-a.md',
          stepFile2(fields: <String, String>{'tdd': 'strict'}),
        );
      final GateResult r = await run(
        shell: FlutterShell(<String>[
          'answers 42',
          'answers 43 again',
        ], failing: true),
      );
      expect(r.data['lost_cases'], isEmpty);
      expect(r.data['weakened_tests'], isEmpty);
      expect(r.data['failing_cases'], isEmpty);
      expect(r.summary, isNot(contains('lost')));
      expect(r.summary, isNot(contains('weakened')));
      expect(r.summary, isNot(contains('failing')));
    });
  });

  group('a case the static scan cannot name', () {
    const String interpolated = r'''

void main() {
  for (final n in [42]) {
    test('answers $n', () {
      expect(answer(), n);
    });
  }
}
''';

    Future<void> commitInterpolatedRed() async {
      f.write('packages/demo/test/answer_01_01_test.dart', interpolated);
      await f.git(<String>['add', '.']);
      await f.git(<String>[
        'commit',
        '-q',
        '-m',
        'red\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: red',
      ]);
    }

    test('is found by the test run, as the red gate finds it', () async {
      await commitInterpolatedRed();
      final FlutterShell shell = FlutterShell(<String>['answers 42']);
      final Workspace ws = Workspace(
        f.dir.path,
        shell,
        files: const IoFileStore(),
      );
      final GateResult r = await check(
        await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)),
        configFiles: IoConfigFiles(ws.files),
      );
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(
        shell.flutterCalls.single,
        contains('test/answer_01_01_test.dart'),
      );
    });

    test('is still missing when the run does not report it', () async {
      await commitInterpolatedRed();
      final Workspace ws = Workspace(
        f.dir.path,
        FlutterShell(<String>['answers 41']),
        files: const IoFileStore(),
      );
      final GateResult r = await check(
        await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)),
        configFiles: IoConfigFiles(ws.files),
      );
      expect(r.data['missing_cases'], <Matcher>[contains('"answers 42"')]);
    });

    test('costs no test run when the scan names every case', () async {
      await commitRed();
      final FlutterShell shell = FlutterShell(<String>[]);
      final Workspace ws = Workspace(
        f.dir.path,
        shell,
        files: const IoFileStore(),
      );
      final GateResult r = await check(
        await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)),
        configFiles: IoConfigFiles(ws.files),
      );
      expect(r.data['missing_cases'], isEmpty);
      expect(shell.flutterCalls, isEmpty);
    });

    test('a case in a file that does not compile is missing', () async {
      await commitInterpolatedRed();
      final Workspace ws = Workspace(
        f.dir.path,
        FlutterShell(
          <String>['loading test/answer_01_01_test.dart', 'answers 42'],
          failing: true,
          passing: <String>{'answers 42'},
          errors: <String, String>{
            'loading test/answer_01_01_test.dart': 'Compilation failed',
          },
        ),
        files: const IoFileStore(),
      );
      final GateResult r = await check(
        await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)),
        configFiles: IoConfigFiles(ws.files),
      );
      expect(r.data['missing_cases'], <String>[
        'packages/demo/test/answer_01_01_test.dart: "answers 42"',
      ]);
    });

    test(
      'a case the scan misses is listed before one the run misses',
      () async {
        f.write(
          'docs/specs/topic/chains/01-first/01-01-a.md',
          stepFile2(
            fields: <String, String>{
              'tests':
                  '\n  - file: packages/demo/test/answer_01_01_test.dart'
                  '\n    cases: ["answers 42"]'
                  '\n  - file: packages/demo/test/gone_test.dart'
                  '\n    cases: ["answers 1"]',
            },
          ),
        );
        await commitInterpolatedRed();
        final Workspace ws = Workspace(
          f.dir.path,
          FlutterShell(<String>['answers 41']),
          files: const IoFileStore(),
        );
        final GateResult r = await check(
          await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)),
          configFiles: IoConfigFiles(ws.files),
        );
        expect(r.data['missing_cases'], <String>[
          'packages/demo/test/gone_test.dart (file missing)',
          'packages/demo/test/answer_01_01_test.dart: "answers 42"',
        ]);
      },
    );
  });

  test('a golden image the step does not declare is a problem', () async {
    await commitRed();
    f
      ..write('packages/demo/lib/demo.dart', 'int answer() => 42;\n')
      ..write('packages/demo/test/goldens/ci/tile.png', 'png');
    final GateResult r = await check(
      await ctx(),
      configFiles: IoConfigFiles(f.ws.files),
    );
    expect(r.ok, isFalse);
    expect(r.summary, 'golden images changed that goldens: does not declare');
    expect(r.data['undeclared_images'], <String>[
      'A packages/demo/test/goldens/ci/tile.png',
    ]);
  });

  test('only the declared goldens may change their images', () async {
    f.write(
      'docs/specs/topic/chains/01-first/01-01-a.md',
      stepFile(
        id: '01-01',
        extra: 'goldens: [packages/demo/test/goldens/tile_golden_test.dart]\n',
      ),
    );
    await f.git(<String>['commit', '-qam', 'goldens']);
    f.write(
      'packages/demo/test/goldens/tile_golden_test.dart',
      "void main() { goldenTest('tile', fileName: 'tile', builder: x); }\n",
    );
    await commitRed();
    f
      ..write('packages/demo/lib/demo.dart', 'int answer() => 42;\n')
      ..write('packages/demo/test/goldens/ci/tile.png', 'png');
    final GateResult ok = await check(
      await ctx(),
      configFiles: IoConfigFiles(f.ws.files),
    );
    expect(ok.ok, isTrue, reason: '${ok.summary} ${ok.data}');

    f.write('packages/demo/test/goldens/ci/other.png', 'png');
    final GateResult r = await check(
      await ctx(),
      configFiles: IoConfigFiles(f.ws.files),
    );
    expect(r.ok, isFalse);
    expect(r.data['undeclared_images'], <String>[
      'A packages/demo/test/goldens/ci/other.png',
    ]);
  });

  test(
    'the red commit is found by trailer and anchors the step base',
    () async {
      await commitRed();
      final StepContext c = await ctx();
      final String? red = await c.redCommit();
      expect(red, await f.git(<String>['rev-parse', 'HEAD']));
      expect(await c.base(), await f.git(<String>['rev-parse', 'HEAD^']));
    },
  );

  group('the verdict summary', () {
    test('a clean step gets the fixed summary sentence', () async {
      await commitRed();
      f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
      final GateResult r = await check(
        await ctx(),
        configFiles: IoConfigFiles(f.ws.files),
      );
      expect(
        r.summary,
        'check: cases present, in scope, no forbidden patterns, '
        'goldens declared, tests intact',
      );
    });

    test('a planned test file that is absent is a missing case', () async {
      final GateResult r = await check(
        await ctx(),
        configFiles: IoConfigFiles(f.ws.files),
      );
      expect(r.ok, isFalse);
      expect(r.data['missing_cases'], <String>[
        'packages/demo/test/answer_01_01_test.dart (file missing)',
      ]);
      expect(r.summary, '1 planned case(s) missing');
    });

    test(
      'an agent commit of pubspec.lock and .agent/ files is in scope',
      () async {
        await commitRed();
        f
          ..write('pubspec.lock', 'lock\n')
          ..write('.agent/state.json', '{}\n');
        await f.git(<String>['add', '.']);
        await f.git(<String>[
          'commit',
          '-q',
          '-m',
          'green\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: green',
        ]);
        final GateResult r = await check(
          await ctx(),
          configFiles: IoConfigFiles(f.ws.files),
        );
        expect(r.data['outside_packages'], isEmpty);
      },
    );

    test(
      'out-of-scope and pubspec problems are joined in that order',
      () async {
        await commitRed();
        f
          ..write('apps/smriti/lib/x.dart', 'void x() {}\n')
          ..write('packages/demo/pubspec.yaml', 'name: demo\nversion: 0.1.1\n');
        await f.git(<String>['add', '.']);
        await f.git(<String>[
          'commit',
          '-q',
          '-m',
          'green\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: green',
        ]);
        final GateResult r = await check(
          await ctx(),
          configFiles: IoConfigFiles(f.ws.files),
        );
        expect(
          r.summary,
          'changes outside demo; pubspec files changed by agents: '
          'packages/demo/pubspec.yaml',
        );
      },
    );
  });
}
