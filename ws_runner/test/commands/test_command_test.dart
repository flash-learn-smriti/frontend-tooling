import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import '../support/fixture_host.dart';

class _RecordingHostFiles implements HostFiles {
  final List<String> paths = <String>[];

  @override
  File file(String path) {
    paths.add(path);
    return File(path);
  }

  @override
  Directory directory(String path) {
    paths.add(path);
    return Directory(path);
  }
}

class Call {
  Call(this.executable, this.arguments, this.dir);
  final String executable;
  final List<String> arguments;
  final String dir;
}

class FakeRunner implements ProcessRunner {
  FakeRunner(this.script);

  final Map<String, ProcessOutput> script;
  final List<Call> calls = <Call>[];

  @override
  Future<ProcessOutput> run(
    String executable,
    List<String> arguments, {
    required String workingDirectory,
    Map<String, String>? environment,
  }) async {
    calls.add(Call(executable, arguments, workingDirectory));
    return script[p.basename(workingDirectory)] ??
        const ProcessOutput(0, '00:01 +1: All tests passed!');
  }
}

class _InspectingRunner extends FakeRunner {
  _InspectingRunner(this.onRun) : super(<String, ProcessOutput>{});

  final void Function() onRun;

  @override
  Future<ProcessOutput> run(
    String executable,
    List<String> arguments, {
    required String workingDirectory,
    Map<String, String>? environment,
  }) {
    calls.add(Call(executable, arguments, workingDirectory));
    onRun();
    return Future<ProcessOutput>.value(
      const ProcessOutput(0, '00:01 +1: All tests passed!'),
    );
  }
}

void main() {
  late Directory tmp;
  late String root;

  void pkg(String name, {bool flutter = false, bool tests = true}) {
    final Directory dir = Directory(p.join(root, 'packages', name))
      ..createSync(recursive: true);
    File(p.join(dir.path, 'pubspec.yaml')).writeAsStringSync(
      'name: $name\n'
      '${flutter ? 'dependencies:\n  flutter:\n    sdk: flutter\n' : ''}',
    );
    if (tests) {
      Directory(p.join(dir.path, 'test')).createSync();
    }
  }

  void workspace(List<String> names) {
    File(p.join(root, 'pubspec.yaml')).writeAsStringSync(
      'name: root\nworkspace:\n'
      '${names.map((String n) => '  - packages/$n\n').join()}',
    );
  }

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('ws_test_');
    root = tmp.path;
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  TestOptions opts({
    int cores = 8,
    int? jobs,
    int? shardIndex,
    int? totalShards,
    bool verbose = false,
    bool coverage = false,
    bool bundle = true,
    String? recordTimingsTo,
  }) => TestOptions(
    coverage: coverage,
    root: root,
    cores: cores,
    jobs: jobs,
    shardIndex: shardIndex,
    totalShards: totalShards,
    verbose: verbose,
    bundle: bundle,
    recordTimingsTo: recordTimingsTo,
    host: kFixtureHost,
  );

  test('on 8 cores with 4 jobs runs flutter test or dart test with --concurrency=2 (A1)', () async {
    pkg('a', flutter: true);
    pkg('b');
    workspace(<String>['a', 'b']);
    final FakeRunner runner = FakeRunner(<String, ProcessOutput>{});
    await runTests(opts(jobs: 4), runner: runner, out: StringBuffer());
    final Map<String, Call> byDir = <String, Call>{
      for (final Call c in runner.calls) p.basename(c.dir): c,
    };
    expect(byDir['a']!.executable, 'flutter');
    expect(byDir['a']!.arguments, <String>[
      'test',
      '--no-pub',
      '--concurrency=2',
    ]);
    expect(byDir['b']!.executable, 'dart');
    expect(byDir['b']!.arguments, <String>['test', '--concurrency=2']);
    expect(p.normalize(byDir['a']!.dir), p.join(root, 'packages', 'a'));
  });

  test('a given concurrency wins over cores / jobs', () async {
    pkg('a');
    workspace(<String>['a']);
    final FakeRunner runner = FakeRunner(<String, ProcessOutput>{});
    await runTests(
      TestOptions(
        root: root,
        cores: 20,
        jobs: 3,
        concurrency: 2,
        bundle: false,
        host: kFixtureHost,
      ),
      runner: runner,
      out: StringBuffer(),
    );
    expect(runner.calls.single.arguments, <String>['test', '--concurrency=2']);
  });

  test('asks admit before starting a package beyond the first', () async {
    pkg('a');
    pkg('b');
    workspace(<String>['a', 'b']);
    int asked = 0;
    final int code = await runTests(
      TestOptions(
        root: root,
        cores: 8,
        jobs: 2,
        bundle: false,
        host: kFixtureHost,
        admit: () async {
          asked++;
          return true;
        },
      ),
      runner: FakeRunner(<String, ProcessOutput>{}),
      out: StringBuffer(),
    );
    expect(code, 0);
    expect(asked, 1);
  });

  group('bundling', () {
    void testFile(
      String name,
      String rel, [
      String content = 'void main() {}\n',
    ]) => File(p.join(root, 'packages', name, rel))
      ..createSync(recursive: true)
      ..writeAsStringSync(content);

    List<String> bundlesOf(String name) => <String>[
      for (final FileSystemEntity e in Directory(
        p.join(root, 'packages', name, 'test'),
      ).listSync(recursive: true))
        if (p.basename(e.path).startsWith('.ws_bundle_')) p.basename(e.path),
    ];

    test('passes the bundles and standalone files after the flags, and removes the bundles', () async {
      pkg('a', flutter: true);
      workspace(<String>['a']);
      testFile('a', 'test/x_test.dart');
      testFile('a', 'test/y_test.dart');
      testFile(
        'a',
        'test/z_test.dart',
        "@TestOn('vm')\nlibrary;\nvoid main() {}\n",
      );
      final List<String> seen = <String>[];
      final FakeRunner runner = _InspectingRunner(
        () => seen.addAll(bundlesOf('a')),
      );
      await runTests(opts(jobs: 4), runner: runner, out: StringBuffer());
      expect(runner.calls.single.arguments, <String>[
        'test',
        '--no-pub',
        '--concurrency=2',
        'test/.ws_bundle_0.dart',
        'test/.ws_bundle_1.dart',
        'test/z_test.dart',
      ]);
      expect(seen, hasLength(2));
      expect(bundlesOf('a'), isEmpty);
    });

    test('removes the bundles even when the run throws', () async {
      pkg('a');
      workspace(<String>['a']);
      testFile('a', 'test/x_test.dart');
      final FakeRunner runner = _InspectingRunner(
        () => throw StateError('boom'),
      );
      await runTests(opts(jobs: 1), runner: runner, out: StringBuffer());
      expect(bundlesOf('a'), isEmpty);
    });

    test('--no-bundle passes no file arguments and writes nothing', () async {
      pkg('a');
      workspace(<String>['a']);
      testFile('a', 'test/x_test.dart');
      final List<String> seen = <String>[];
      final FakeRunner runner = _InspectingRunner(
        () => seen.addAll(bundlesOf('a')),
      );
      await runTests(
        opts(jobs: 4, bundle: false),
        runner: runner,
        out: StringBuffer(),
      );
      expect(runner.calls.single.arguments, <String>[
        'test',
        '--concurrency=2',
      ]);
      expect(seen, isEmpty);
    });

    test(
      'hints a re-run per failing file, from the group name in the test name',
      () async {
        pkg('a', flutter: true);
        workspace(<String>['a']);
        testFile('a', 'test/x_test.dart');
        final FakeRunner runner = FakeRunner(<String, ProcessOutput>{
          'a': const ProcessOutput(
            1,
            '00:01 +0 -1: test/x_test.dart does X [E]\n'
            '00:02 +0 -2: test/sub/y_test.dart does Y [E]\n'
            '00:02 +0 -3: test/sub/y_test.dart does Z [E]\n',
          ),
        });
        final StringBuffer out = StringBuffer();
        await runTests(opts(jobs: 1), runner: runner, out: out);
        expect(
          out.toString(),
          contains(
            '    re-run: cd packages/a && flutter test test/sub/y_test.dart\n'
            '    re-run: cd packages/a && flutter test test/x_test.dart\n',
          ),
        );
        expect(
          out.toString(),
          isNot(contains('re-run: cd packages/a && flutter test\n')),
        );
      },
    );

    test('caps the per-file hints and counts the rest', () async {
      pkg('a');
      workspace(<String>['a']);
      final StringBuffer log = StringBuffer();
      for (int i = 0; i < 12; i++) {
        log.writeln(
          '00:01 +0 -1: test/f${i.toString().padLeft(2, '0')}_test.dart t [E]',
        );
      }
      final StringBuffer out = StringBuffer();
      await runTests(
        opts(jobs: 1),
        runner: FakeRunner(<String, ProcessOutput>{
          'a': ProcessOutput(1, log.toString()),
        }),
        out: out,
      );
      expect('re-run:'.allMatches(out.toString()), hasLength(10));
      expect(out.toString(), contains('…and 2 more'));
    });

    test(
      'falls back to the generic hint when no file can be derived',
      () async {
        pkg('a');
        workspace(<String>['a']);
        final StringBuffer out = StringBuffer();
        await runTests(
          opts(jobs: 1),
          runner: FakeRunner(<String, ProcessOutput>{
            'a': const ProcessOutput(1, '00:01 +0 -1: some test [E]\n'),
          }),
          out: out,
        );
        expect(
          out.toString(),
          contains('    re-run: cd packages/a && dart test\n'),
        );
      },
    );

    test(
      'a failing bundled test reads as its file and is not a compile failure',
      () async {
        pkg('a');
        workspace(<String>['a']);
        testFile('a', 'test/x_test.dart');
        final StringBuffer out = StringBuffer();
        await runTests(
          opts(jobs: 1, cores: 1),
          runner: FakeRunner(<String, ProcessOutput>{
            'a': ProcessOutput(
              1,
              '00:01 +0 -1: $root/packages/a/test/.ws_bundle_0.dart: '
              'test/x_test.dart adds two [E]\n',
            ),
          }),
          out: out,
        );
        expect(
          out.toString(),
          contains('    packages/a/test/x_test.dart: adds two\n'),
        );
        expect(out.toString(), isNot(contains('failed to compile')));
        expect(
          out.toString(),
          contains('    re-run: cd packages/a && dart test test/x_test.dart\n'),
        );
      },
    );

    test('a bundle that fails to compile lists its member files', () async {
      pkg('a');
      workspace(<String>['a']);
      testFile('a', 'test/x_test.dart');
      testFile('a', 'test/y_test.dart');
      final StringBuffer out = StringBuffer();
      await runTests(
        opts(jobs: 1, cores: 1),
        runner: FakeRunner(<String, ProcessOutput>{
          'a': const ProcessOutput(
            1,
            '00:01 +0 -1: loading test/.ws_bundle_0.dart [E]\n',
          ),
        }),
        out: out,
      );
      expect(
        out.toString(),
        contains('bundle .ws_bundle_0.dart failed to compile'),
      );
      expect(
        out.toString(),
        contains('      test/x_test.dart\n      test/y_test.dart\n'),
      );
    });
  });

  test('prints the ALL TESTS PASSED tail and returns 0 (A4)', () async {
    pkg('a');
    pkg('b');
    pkg('c');
    workspace(<String>['a', 'b', 'c']);
    final FakeRunner runner = FakeRunner(<String, ProcessOutput>{
      'a': const ProcessOutput(0, '\x1B[32m00:03 +12: All tests passed!'),
      'b': const ProcessOutput(0, '00:01 +5: All tests passed!'),
      'c': const ProcessOutput(0, '00:01 +7: All tests passed!'),
    });
    final StringBuffer out = StringBuffer();
    final int code = await runTests(opts(jobs: 1), runner: runner, out: out);
    const String bar =
        '================================================================';
    expect(code, 0);
    expect(
      out.toString(),
      'Running tests in 3 packages\n'
      '\n'
      '  ${'a'.padRight(18)} PASS (12 tests)\n'
      '  ${'b'.padRight(18)} PASS (5 tests)\n'
      '  ${'c'.padRight(18)} PASS (7 tests)\n'
      '\n'
      '$bar\n'
      'ALL TESTS PASSED  (3/3 packages)\n'
      '$bar\n',
    );
  });

  test('prints the TESTS FAILED tail, in name order, and returns 1 (A5)', () async {
    pkg('core');
    pkg('feature_deck', flutter: true);
    pkg('ok');
    workspace(<String>['core', 'feature_deck', 'ok']);
    final FakeRunner runner = FakeRunner(<String, ProcessOutput>{
      'core': const ProcessOutput(1, 'Error: compile failed\rflutter pub get'),
      'feature_deck': ProcessOutput(
        1,
        '00:02 +3 -2: $root/packages/feature_deck/test/x.dart: adds a card [E]\n'
        '00:02 +3 -2: deletes a deck [E]\n'
        '00:02 +3 -2: deletes a deck [E]',
      ),
    });
    final StringBuffer out = StringBuffer();
    final int code = await runTests(opts(jobs: 3), runner: runner, out: out);
    const String bar =
        '================================================================';
    expect(code, 1);
    final String s = out.toString();
    expect(s, contains('  ${'core'.padRight(18)} FAIL\n'));
    expect(s, contains('---------------- output: core ----------------\n'));
    expect(s, contains('Error: compile failed\nflutter pub get'));
    expect(
      s.substring(s.indexOf('$bar\nTESTS FAILED')),
      '$bar\n'
      'TESTS FAILED  (2/3 packages)\n'
      '$bar\n'
      'core  (packages/core)\n'
      '    (no test names — the package failed to build; see its output above)\n'
      '    re-run: cd packages/core && dart test\n'
      'feature_deck  (packages/feature_deck)\n'
      '    deletes a deck\n'
      '    packages/feature_deck/test/x.dart: adds a card\n'
      '    re-run: cd packages/feature_deck && flutter test\n'
      '\n'
      "note: tests run with --no-pub; run 'just deps' if dependencies are stale\n",
    );
  });

  test("with a shard runs only that shard's packages (A6)", () async {
    for (final String n in <String>['a', 'b', 'c', 'd']) {
      pkg(n);
    }
    workspace(<String>['a', 'b', 'c', 'd']);
    Directory(p.join(root, 'tool', 'ws_runner')).createSync(recursive: true);
    File(p.join(root, 'tool', 'ws_runner', 'timings.json')).writeAsStringSync(
      jsonEncode(<String, int>{'a': 100, 'b': 60, 'c': 50, 'd': 40}),
    );
    final FakeRunner runner = FakeRunner(<String, ProcessOutput>{});
    final StringBuffer out = StringBuffer();
    await runTests(
      opts(jobs: 1, shardIndex: 1, totalShards: 2),
      runner: runner,
      out: out,
    );
    expect(runner.calls.map((Call c) => p.basename(c.dir)).toSet(), <String>{
      'b',
      'c',
    });
    expect(out.toString(), startsWith('Running tests in 2 packages'));
  });

  test("records the finished packages' times locally and in recordTimingsTo "
      '(A8)', () async {
    pkg('a');
    pkg('b');
    workspace(<String>['a', 'b']);
    final String extra = p.join(root, 'out', 'timings.json');
    await runTests(
      opts(jobs: 2, recordTimingsTo: extra),
      runner: FakeRunner(<String, ProcessOutput>{}),
      out: StringBuffer(),
    );
    final Map<String, Duration> local = TimingStore(
      p.join(root, '.dart_tool', 'ws_runner', 'timings.json'),
    ).read();
    expect(local.keys, <String>['a', 'b']);
    expect(TimingStore(extra).read().keys, <String>['a', 'b']);
  });

  test("verbose prints each package's whole log as one block (A3)", () async {
    pkg('a');
    workspace(<String>['a']);
    final FakeRunner runner = FakeRunner(<String, ProcessOutput>{
      'a': const ProcessOutput(0, 'line one\n00:01 +4: All tests passed!'),
    });
    final StringBuffer out = StringBuffer();
    await runTests(opts(verbose: true), runner: runner, out: out);
    expect(
      out.toString(),
      contains(
        '  ${'a'.padRight(18)} \n'
        'line one\n00:01 +4: All tests passed!\n',
      ),
    );
  });

  test(
    'prints no packages with a test/ directory found and returns 1',
    () async {
      pkg('a', tests: false);
      workspace(<String>['a']);
      final StringBuffer out = StringBuffer();
      final int code = await runTests(
        opts(),
        runner: FakeRunner(<String, ProcessOutput>{}),
        out: out,
      );
      expect(code, 1);
      expect(out.toString(), 'no packages with a test/ directory found\n');
    },
  );

  test('verbose prints a failing package log and the failed tail', () async {
    pkg('a');
    workspace(<String>['a']);
    final StringBuffer out = StringBuffer();
    final int code = await runTests(
      opts(verbose: true),
      runner: FakeRunner(<String, ProcessOutput>{
        'a': const ProcessOutput(1, '00:01 +0 -1: adds one [E]'),
      }),
      out: out,
    );
    expect(code, 1);
    expect(
      out.toString(),
      contains('  ${'a'.padRight(18)} \n00:01 +0 -1: adds one [E]\n'),
    );
    expect(out.toString(), contains('TESTS FAILED  (1/1 packages)'));
    expect(out.toString(), contains('    adds one\n'));
  });

  test('a passing package without a test count prints PASS alone', () async {
    pkg('a');
    workspace(<String>['a']);
    final StringBuffer out = StringBuffer();
    await runTests(
      opts(jobs: 1),
      runner: FakeRunner(<String, ProcessOutput>{
        'a': const ProcessOutput(0, 'no counter here'),
      }),
      out: out,
    );
    expect(out.toString(), contains('  ${'a'.padRight(18)} PASS\n'));
    expect(out.toString(), isNot(contains('PASS (')));
  });

  test(
    'a compile failure of an unplanned bundle names no member files',
    () async {
      pkg('a');
      workspace(<String>['a']);
      final StringBuffer out = StringBuffer();
      await runTests(
        opts(jobs: 1, bundle: false),
        runner: FakeRunner(<String, ProcessOutput>{
          'a': const ProcessOutput(
            1,
            '00:01 +0 -1: loading test/.ws_bundle_0.dart [E]\n',
          ),
        }),
        out: out,
      );
      expect(
        out.toString(),
        contains(
          '    bundle .ws_bundle_0.dart failed to compile; a member file is '
          'the culprit\n'
          '    re-run: cd packages/a && dart test\n',
        ),
      );
    },
  );

  test(
    'an unattributed failure adds the generic re-run after file hints',
    () async {
      pkg('a');
      workspace(<String>['a']);
      final StringBuffer out = StringBuffer();
      await runTests(
        opts(jobs: 1),
        runner: FakeRunner(<String, ProcessOutput>{
          'a': const ProcessOutput(
            1,
            '00:01 +0 -1: test/x_test.dart does X [E]\n'
            '00:01 +0 -2: broken setup [E]\n',
          ),
        }),
        out: out,
      );
      expect(
        out.toString(),
        contains(
          '    re-run: cd packages/a && dart test test/x_test.dart\n'
          '    re-run: cd packages/a && dart test\n',
        ),
      );
    },
  );

  test(
    'a failing log that ends in a newline is not given a second one',
    () async {
      pkg('a');
      workspace(<String>['a']);
      const String bar =
          '================================================================';
      final StringBuffer out = StringBuffer();
      final int code = await runTests(
        opts(jobs: 1),
        runner: FakeRunner(<String, ProcessOutput>{
          'a': const ProcessOutput(1, 'boom\n'),
        }),
        out: out,
      );
      expect(code, 1);
      expect(
        out.toString(),
        contains('---------------- output: a ----------------\nboom\n\n$bar\n'),
      );
    },
  );

  test(
    'a package with an empty test directory runs without bundle files',
    () async {
      pkg('a');
      workspace(<String>['a']);
      final FakeRunner runner = FakeRunner(<String, ProcessOutput>{});
      await runTests(opts(jobs: 1), runner: runner, out: StringBuffer());
      expect(runner.calls.single.arguments, <String>[
        'test',
        '--concurrency=8',
      ]);
    },
  );

  test('coverage passes the coverage flags to flutter and dart test and merges coverage/lcov.info (A9)', () async {
    pkg('a', flutter: true);
    pkg('b');
    pkg('c');
    workspace(<String>['a', 'b', 'c']);
    final _LcovRunner runner = _LcovRunner(<String, String>{
      'a': 'SF:lib/a.dart\nDA:1,1\nend_of_record\n',
      'b': 'SF:$root/packages/b/lib/b.dart\nDA:2,0\nend_of_record\n',
      'c': 'SF:lib/c.dart\nend_of_record\n',
    }, failing: 'c');
    File(p.join(root, 'packages', 'c', 'coverage', 'lcov.info'))
      ..createSync(recursive: true)
      ..writeAsStringSync('SF:lib/stale.dart\nend_of_record\n');
    final int code = await runTests(
      opts(jobs: 1, coverage: true),
      runner: runner,
      out: StringBuffer(),
    );
    expect(code, 1);
    final Map<String, List<String>> args = <String, List<String>>{
      for (final Call c in runner.calls) p.basename(c.dir): c.arguments,
    };
    expect(args['a'], <String>[
      'test',
      '--no-pub',
      '--concurrency=8',
      '--coverage',
      '--branch-coverage',
    ]);
    expect(args['b'], <String>[
      'test',
      '--concurrency=8',
      '--coverage-path=coverage/lcov.info',
      '--branch-coverage',
    ]);
    expect(
      File(p.join(root, 'coverage', 'lcov.info')).readAsStringSync(),
      'SF:packages/a/lib/a.dart\nDA:1,1\nend_of_record\n'
      'SF:packages/b/lib/b.dart\nDA:2,0\nend_of_record\n'
      'SF:packages/c/lib/c.dart\nend_of_record\n',
    );
  });

  test('reads and writes the package and merged coverage files through TestOptions.files', () async {
    pkg('a', flutter: true);
    workspace(<String>['a']);
    File(p.join(root, 'packages', 'a', 'test', 'x_test.dart'))
        .writeAsStringSync('void main() {}\n');
    final _RecordingHostFiles files = _RecordingHostFiles();
    await runTests(
      TestOptions(
        root: root,
        cores: 8,
        jobs: 1,
        coverage: true,
        host: kFixtureHost,
        files: files,
      ),
      runner: _LcovRunner(<String, String>{
        'a': 'SF:lib/a.dart\nend_of_record\n',
      }),
      out: StringBuffer(),
    );
    expect(
      files.paths,
      containsAll(<String>[
        p.join(root, 'packages', 'a', 'coverage', 'lcov.info'),
        p.join(root, 'packages', 'a', 'test', '.ws_bundle_0.dart'),
        p.join(root, 'coverage', 'lcov.info'),
      ]),
    );
  });

  test('reads the workspace, the host config and the timings through TestOptions.files', () async {
    pkg('a');
    workspace(<String>['a']);
    final _RecordingHostFiles files = _RecordingHostFiles();
    final String extra = p.join(root, 'out', 'timings.json');
    await runTests(
      TestOptions(
        root: root,
        cores: 8,
        jobs: 1,
        shardIndex: 0,
        totalShards: 1,
        recordTimingsTo: extra,
        files: files,
      ),
      runner: FakeRunner(<String, ProcessOutput>{}),
      out: StringBuffer(),
    );
    expect(
      files.paths,
      containsAll(<String>[
        p.join(root, 'pubspec.yaml'),
        p.join(root, 'tooling.yaml'),
        p.join(root, '.dart_tool', 'ws_runner', 'timings.json'),
        extra,
      ]),
    );
  });
}

class _LcovRunner extends FakeRunner {
  _LcovRunner(this.lcov, {this.failing}) : super(<String, ProcessOutput>{});
  final Map<String, String> lcov;
  final String? failing;

  @override
  Future<ProcessOutput> run(
    String executable,
    List<String> arguments, {
    required String workingDirectory,
    Map<String, String>? environment,
  }) async {
    final String name = p.basename(workingDirectory);
    if (arguments.any((String a) => a.startsWith('--coverage'))) {
      File(p.join(workingDirectory, 'coverage', 'lcov.info'))
        ..createSync(recursive: true)
        ..writeAsStringSync(lcov[name]!);
    }
    await super.run(
      executable,
      arguments,
      workingDirectory: workingDirectory,
      environment: environment,
    );
    return ProcessOutput(name == failing ? 1 : 0, '00:01 +1: done');
  }
}
