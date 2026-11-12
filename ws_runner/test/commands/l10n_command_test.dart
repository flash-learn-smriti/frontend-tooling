import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

class FakeRunner implements ProcessRunner {
  FakeRunner({this.fail = const {}});
  final Set<String> fail;
  final calls = <(List<String>, String)>[];
  int running = 0, peak = 0;

  @override
  Future<ProcessOutput> run(
    String executable,
    List<String> arguments, {
    required String workingDirectory,
    Map<String, String>? environment,
  }) async {
    calls.add(([executable, ...arguments], workingDirectory));
    peak = ++running > peak ? running : peak;
    await Future<void>.delayed(const Duration(milliseconds: 10));
    running--;
    final bad = fail.contains(p.basename(workingDirectory));
    return ProcessOutput(bad ? 1 : 0, bad ? 'boom' : 'fine');
  }
}

void main() {
  late Directory tmp;
  late String root;

  void pkg(String name, {bool l10n = true}) {
    final dir = Directory(p.join(root, 'packages', name))
      ..createSync(recursive: true);
    File(p.join(dir.path, 'pubspec.yaml')).writeAsStringSync('name: $name\n');
    if (l10n) File(p.join(dir.path, 'l10n.yaml')).writeAsStringSync('x: y\n');
  }

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('ws_l10n_');
    root = tmp.path;
    pkg('a');
    pkg('b');
    pkg('c');
    pkg('plain', l10n: false);
    File(p.join(root, 'pubspec.yaml')).writeAsStringSync(
      'name: root\nworkspace:\n'
      '${['a', 'b', 'c', 'plain'].map((n) => '  - packages/$n\n').join()}',
    );
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  Future<(int, FakeRunner, String)> go({
    Set<String> fail = const {},
    int? jobs,
  }) async {
    final r = FakeRunner(fail: fail);
    final out = StringBuffer();
    final code = await runL10n(
      TaskOptions(root: root, cores: 8, jobs: jobs),
      runner: r,
      out: out,
    );
    return (code, r, '$out');
  }

  test('runs flutter gen-l10n once in each member with an l10n.yaml, '
      'at most jobs at a time (A12)', () async {
    final (code, r, _) = await go(jobs: 2);
    expect(code, 0);
    expect(r.calls.map((c) => c.$1), everyElement(['flutter', 'gen-l10n']));
    expect(r.calls.map((c) => p.basename(c.$2)).toSet(), {'a', 'b', 'c'});
    expect(r.calls, hasLength(3));
    expect(r.peak, lessThanOrEqualTo(2));
  });

  test("prints a failing package's output, still finishes the others and "
      'returns 1 (A12)', () async {
    final (code, r, out) = await go(fail: {'b'});
    expect(code, 1);
    expect(r.calls, hasLength(3));
    expect(out, contains('boom'));
    expect(out, contains('FAIL'));
  });

  test(
    'prints one ok line per package and returns 0 when all pass (A12)',
    () async {
      final (code, _, out) = await go();
      expect(code, 0);
      expect(
        RegExp(r'^  \w+\s+ok$', multiLine: true).allMatches(out),
        hasLength(3),
      );
    },
  );
}
