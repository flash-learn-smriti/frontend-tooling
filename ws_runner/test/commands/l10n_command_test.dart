import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

class FakeRunner implements ProcessRunner {
  FakeRunner({this.fail = const <String>{}});
  final Set<String> fail;
  final List<(List<String>, String)> calls = <(List<String>, String)>[];
  int running = 0;
  int peak = 0;

  @override
  Future<ProcessOutput> run(
    String executable,
    List<String> arguments, {
    required String workingDirectory,
    Map<String, String>? environment,
  }) async {
    calls.add((<String>[executable, ...arguments], workingDirectory));
    peak = ++running > peak ? running : peak;
    // lint-allow: smriti/wall-clock-wait — keeps the fake process busy so the peak concurrency is observable
    await Future<void>.delayed(const Duration(milliseconds: 10));
    running--;
    final bool bad = fail.contains(p.basename(workingDirectory));
    return ProcessOutput(bad ? 1 : 0, bad ? 'boom' : 'fine');
  }
}

void main() {
  late Directory tmp;
  late String root;

  void pkg(String name, {bool l10n = true}) {
    final Directory dir = Directory(p.join(root, 'packages', name))
      ..createSync(recursive: true);
    File(p.join(dir.path, 'pubspec.yaml')).writeAsStringSync('name: $name\n');
    if (l10n) {
      File(p.join(dir.path, 'l10n.yaml')).writeAsStringSync('x: y\n');
    }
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
      '${<String>['a', 'b', 'c', 'plain'].map((String n) => '  - packages/$n\n').join()}',
    );
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  Future<(int, FakeRunner, String)> go({
    Set<String> fail = const <String>{},
    int? jobs,
  }) async {
    final FakeRunner r = FakeRunner(fail: fail);
    final StringBuffer out = StringBuffer();
    final int code = await runL10n(
      TaskOptions(root: root, cores: 8, jobs: jobs),
      runner: r,
      out: out,
    );
    return (code, r, '$out');
  }

  test('runs flutter gen-l10n once in each member with an l10n.yaml, '
      'at most jobs at a time (A12)', () async {
    final (int code, FakeRunner r, _) = await go(jobs: 2);
    expect(code, 0);
    expect(
      r.calls.map(((List<String>, String) c) => c.$1),
      everyElement(<String>['flutter', 'gen-l10n']),
    );
    expect(
      r.calls.map(((List<String>, String) c) => p.basename(c.$2)).toSet(),
      <String>{'a', 'b', 'c'},
    );
    expect(r.calls, hasLength(3));
    expect(r.peak, lessThanOrEqualTo(2));
  });

  test("prints a failing package's output, still finishes the others and "
      'returns 1 (A12)', () async {
    final (int code, FakeRunner r, String out) = await go(fail: <String>{'b'});
    expect(code, 1);
    expect(r.calls, hasLength(3));
    expect(out, contains('boom'));
    expect(out, contains('FAIL'));
  });

  test(
    'prints one ok line per package and returns 0 when all pass (A12)',
    () async {
      final (int code, _, String out) = await go();
      expect(code, 0);
      expect(
        RegExp(r'^  \w+\s+ok$', multiLine: true).allMatches(out),
        hasLength(3),
      );
    },
  );
}
