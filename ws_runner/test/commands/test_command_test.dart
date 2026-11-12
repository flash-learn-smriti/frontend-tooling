import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

class Call {
  Call(this.executable, this.arguments, this.dir);
  final String executable;
  final List<String> arguments;
  final String dir;
}

class FakeRunner implements ProcessRunner {
  FakeRunner(this.script);

  /// package dir basename -> output
  final Map<String, ProcessOutput> script;
  final calls = <Call>[];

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

void main() {
  late Directory tmp;
  late String root;

  void pkg(String name, {bool flutter = false, bool tests = true}) {
    final dir = Directory(p.join(root, 'packages', name))
      ..createSync(recursive: true);
    File(p.join(dir.path, 'pubspec.yaml')).writeAsStringSync(
      'name: $name\n'
      '${flutter ? 'dependencies:\n  flutter:\n    sdk: flutter\n' : ''}',
    );
    if (tests) Directory(p.join(dir.path, 'test')).createSync();
  }

  void workspace(List<String> names) {
    File(p.join(root, 'pubspec.yaml')).writeAsStringSync(
      'name: root\nworkspace:\n'
      '${names.map((n) => '  - packages/$n\n').join()}',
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
    String? recordTimingsTo,
  }) => TestOptions(
    coverage: coverage,
    root: root,
    cores: cores,
    jobs: jobs,
    shardIndex: shardIndex,
    totalShards: totalShards,
    verbose: verbose,
    recordTimingsTo: recordTimingsTo,
  );

  test(
    'runs flutter test --no-pub --concurrency=2 for Flutter packages and '
    'dart test --concurrency=2 for the others on 8 cores with jobs 4 (A1)',
    () async {
      pkg('a', flutter: true);
      pkg('b');
      workspace(['a', 'b']);
      final runner = FakeRunner({});
      await runTests(opts(jobs: 4), runner: runner, out: StringBuffer());
      final byDir = {for (final c in runner.calls) p.basename(c.dir): c};
      expect(byDir['a']!.executable, 'flutter');
      expect(byDir['a']!.arguments, ['test', '--no-pub', '--concurrency=2']);
      expect(byDir['b']!.executable, 'dart');
      expect(byDir['b']!.arguments, ['test', '--concurrency=2']);
      expect(byDir['a']!.dir, p.join(root, 'packages', 'a'));
    },
  );

  test('prints the ALL TESTS PASSED tail and returns 0 (A4)', () async {
    pkg('a');
    pkg('b');
    pkg('c');
    workspace(['a', 'b', 'c']);
    final runner = FakeRunner({
      'a': const ProcessOutput(0, '\x1B[32m00:03 +12: All tests passed!'),
      'b': const ProcessOutput(0, '00:01 +5: All tests passed!'),
      'c': const ProcessOutput(0, '00:01 +7: All tests passed!'),
    });
    final out = StringBuffer();
    final code = await runTests(opts(jobs: 1), runner: runner, out: out);
    const bar =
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
    workspace(['core', 'feature_deck', 'ok']);
    final runner = FakeRunner({
      'core': const ProcessOutput(1, 'Error: compile failed\rflutter pub get'),
      'feature_deck': ProcessOutput(
        1,
        '00:02 +3 -2: $root/packages/feature_deck/test/x.dart: adds a card [E]\n'
        '00:02 +3 -2: deletes a deck [E]\n'
        '00:02 +3 -2: deletes a deck [E]',
      ),
    });
    final out = StringBuffer();
    final code = await runTests(opts(jobs: 3), runner: runner, out: out);
    const bar =
        '================================================================';
    expect(code, 1);
    final s = out.toString();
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
    for (final n in ['a', 'b', 'c', 'd']) {
      pkg(n);
    }
    workspace(['a', 'b', 'c', 'd']);
    Directory(p.join(root, 'tool', 'ws_runner')).createSync(recursive: true);
    File(p.join(root, 'tool', 'ws_runner', 'timings.json'))
        .writeAsStringSync(jsonEncode({'a': 100, 'b': 60, 'c': 50, 'd': 40}));
    final runner = FakeRunner({});
    final out = StringBuffer();
    await runTests(
      opts(jobs: 1, shardIndex: 1, totalShards: 2),
      runner: runner,
      out: out,
    );
    expect(runner.calls.map((c) => p.basename(c.dir)).toSet(), {'b', 'c'});
    expect(out.toString(), startsWith('Running tests in 2 packages'));
  });

  test("records the finished packages' times locally and in recordTimingsTo "
      '(A8)', () async {
    pkg('a');
    pkg('b');
    workspace(['a', 'b']);
    final extra = p.join(root, 'out', 'timings.json');
    await runTests(
      opts(jobs: 2, recordTimingsTo: extra),
      runner: FakeRunner({}),
      out: StringBuffer(),
    );
    final local = TimingStore(
      p.join(root, '.dart_tool', 'ws_runner', 'timings.json'),
    ).read();
    expect(local.keys, ['a', 'b']);
    expect(TimingStore(extra).read().keys, ['a', 'b']);
  });

  test("verbose prints each package's whole log as one block (A3)", () async {
    pkg('a');
    workspace(['a']);
    final runner = FakeRunner({
      'a': const ProcessOutput(0, 'line one\n00:01 +4: All tests passed!'),
    });
    final out = StringBuffer();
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
      workspace(['a']);
      final out = StringBuffer();
      final code = await runTests(opts(), runner: FakeRunner({}), out: out);
      expect(code, 1);
      expect(out.toString(), 'no packages with a test/ directory found\n');
    },
  );

  test('coverage passes --coverage to flutter test and '
      '--coverage-path=coverage/lcov.info to dart test and writes the merged '
      'coverage/lcov.info (A9)', () async {
    pkg('a', flutter: true);
    pkg('b');
    pkg('c');
    workspace(['a', 'b', 'c']);
    final runner = _LcovRunner({
      'a': 'SF:lib/a.dart\nDA:1,1\nend_of_record\n',
      'b': 'SF:$root/packages/b/lib/b.dart\nDA:2,0\nend_of_record\n',
      'c': 'SF:lib/c.dart\nend_of_record\n',
    }, failing: 'c');
    // a stale file from an earlier run must not leak into the merge
    File(p.join(root, 'packages', 'c', 'coverage', 'lcov.info'))
      ..createSync(recursive: true)
      ..writeAsStringSync('SF:lib/stale.dart\nend_of_record\n');
    final code = await runTests(
      opts(jobs: 1, coverage: true),
      runner: runner,
      out: StringBuffer(),
    );
    expect(code, 1);
    final args = {for (final c in runner.calls) p.basename(c.dir): c.arguments};
    expect(args['a'], ['test', '--no-pub', '--concurrency=8', '--coverage']);
    expect(args['b'], [
      'test',
      '--concurrency=8',
      '--coverage-path=coverage/lcov.info',
    ]);
    expect(
      File(p.join(root, 'coverage', 'lcov.info')).readAsStringSync(),
      'SF:packages/a/lib/a.dart\nDA:1,1\nend_of_record\n'
      'SF:packages/b/lib/b.dart\nDA:2,0\nend_of_record\n'
      'SF:packages/c/lib/c.dart\nend_of_record\n',
    );
  });
}

/// Writes each package's lcov the way its test run would.
class _LcovRunner extends FakeRunner {
  _LcovRunner(this.lcov, {this.failing}) : super({});
  final Map<String, String> lcov;
  final String? failing;

  @override
  Future<ProcessOutput> run(
    String executable,
    List<String> arguments, {
    required String workingDirectory,
    Map<String, String>? environment,
  }) async {
    final name = p.basename(workingDirectory);
    if (arguments.any((a) => a.startsWith('--coverage'))) {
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
