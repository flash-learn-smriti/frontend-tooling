import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

class GateRunner implements ProcessRunner {
  GateRunner({this.fail = const {}, this.gated = false});
  final Set<String> fail;
  final bool gated;
  final started = <String>[];
  final calls = <(List<String>, String)>[];
  final gate = Completer<void>();

  @override
  Future<ProcessOutput> run(
    String executable,
    List<String> arguments, {
    required String workingDirectory,
    Map<String, String>? environment,
  }) async {
    calls.add(([executable, ...arguments], workingDirectory));
    started.add(
      executable == 'flutter' ? 'analyze' : arguments.firstOrNull ?? executable,
    );
    if (gated) await gate.future;
    final bad = fail.contains(executable);
    return ProcessOutput(bad ? 1 : 0, bad ? 'boom $executable' : 'fine');
  }
}

void main() {
  late Directory tmp;
  late String root;
  const checks = [
    LintCheck('boundaries', 'bounds', []),
    LintCheck('motion', 'mot', []),
  ];

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('ws_lint_');
    root = tmp.path;
    for (final n in ['a', 'b']) {
      final d = Directory(p.join(root, 'packages', n))
        ..createSync(recursive: true);
      File(p.join(d.path, 'pubspec.yaml')).writeAsStringSync('name: $n\n');
    }
    File(p.join(root, 'pubspec.yaml')).writeAsStringSync(
      'name: root\nworkspace:\n  - packages/a\n  - packages/b\n',
    );
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  test('starts analyze, boundaries and motion-check before any of them finishes (A13)', () async {
    final r = GateRunner(gated: true);
    final done = runLint(root, runner: r, out: StringBuffer(), checks: checks);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(r.calls, hasLength(3));
    r.gate.complete();
    expect(await done, 0);
  });

  test('runs flutter analyze --no-pub --fatal-infos --fatal-warnings once, at the root, over every member dir (A13)', () async {
    final r = GateRunner();
    await runLint(root, runner: r, out: StringBuffer(), checks: checks);
    final analyze = r.calls.where((c) => c.$1.first == 'flutter').toList();
    expect(analyze, hasLength(1));
    expect(analyze.single.$1, [
      'flutter',
      'analyze',
      '--no-pub',
      '--fatal-infos',
      '--fatal-warnings',
      'packages/a',
      'packages/b',
    ]);
    expect(analyze.single.$2, root);
  });

  test("prints a failing check's whole output, names it in the verdict and returns 1 while the others finish (A13)", () async {
    final r = GateRunner(fail: {'bounds'});
    final out = StringBuffer();
    final code = await runLint(root, runner: r, out: out, checks: checks);
    expect(code, 1);
    expect(r.calls, hasLength(3));
    expect(out.toString(), contains('boom bounds'));
    expect(out.toString(), contains('LINT FAILED: boundaries'));
  });

  test(
    'returns 0 with a passing verdict when every check passes (A13)',
    () async {
      final out = StringBuffer();
      expect(
        await runLint(root, runner: GateRunner(), out: out, checks: checks),
        0,
      );
      expect(out.toString(), contains('LINT PASSED'));
    },
  );

  test('runs the bloc-names check beside the others and names it in the verdict when it fails (A13, A22)', () async {
    final lib = Directory(p.join(root, 'packages', 'a', 'lib'))
      ..createSync(recursive: true);
    File(p.join(lib.path, 'x.dart'))
        .writeAsStringSync('class X extends Cubit<int> {}\n');
    final out = StringBuffer();
    final code = await runLint(
      root,
      runner: GateRunner(),
      out: out,
      checks: checks,
    );
    expect(code, 1);
    expect(out.toString(), contains('packages/a/lib/x.dart:1 X'));
    expect(out.toString(), contains('LINT FAILED: bloc-names'));
  });
}
