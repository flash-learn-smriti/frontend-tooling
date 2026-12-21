import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/gates/domain/mutation_gate.dart';
import 'package:agentctl/src/gates/domain/mutation_hunks.dart';
import 'package:agentctl/src/reporting/domain/run_notes.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const String _kLibPath = 'packages/demo/lib/stamp.dart';

const String _kDiff =
    '''
diff --git a/$_kLibPath b/$_kLibPath
--- a/$_kLibPath
+++ b/$_kLibPath
@@ -3,3 +3,3 @@
 class Stamp {
-  final DateTime at = DateTime.now();
+  final DateTime at = clock.now();
 }
''';

const String _kLib = '''
class Clock {
  const Clock(this.fixed);
  final DateTime fixed;
  DateTime now() => fixed;
}

Clock clock = Clock(DateTime.utc(2026));

class Stamp {
  final DateTime at = clock.now();
}
''';

const String _kWeakTest = '''
import 'package:demo/stamp.dart';

void main() {
  final Object at = Stamp().at;
  if (at is! DateTime) {
    throw StateError('not a DateTime');
  }
}
''';

const String _kStrongTest = '''
import 'package:demo/stamp.dart';

void main() {
  clock = Clock(DateTime.utc(2030, 5, 6));
  if (Stamp().at != DateTime.utc(2030, 5, 6)) {
    throw StateError('stamp ignores the clock');
  }
}
''';

const String _kBrokenDiff =
    '''
diff --git a/$_kLibPath b/$_kLibPath
--- a/$_kLibPath
+++ b/$_kLibPath
@@ -3,3 +3,3 @@
 class Stamp {
-  final DateTime at = DateTime.nowTypo();
+  final DateTime at = clock.now();
 }
''';

class _Tree implements ScratchTree {
  _Tree(this.path, this.hash);

  @override
  final String path;
  @override
  final String hash;

  @override
  Future<void> dispose() async {}
}

class _FileReverter implements HunkReverter {
  _FileReverter(this.root, this.scratch);

  final Directory root;
  final Directory scratch;
  int _n = 0;

  @override
  Future<ScratchTree> revert(MutationHunk hunk) async {
    final Directory copy = Directory(p.join(scratch.path, 't${_n++}'))
      ..createSync(recursive: true);
    for (final FileSystemEntity e in root.listSync(recursive: true)) {
      if (e is! File) {
        continue;
      }
      final File dest = File(
        p.join(copy.path, p.relative(e.path, from: root.path)),
      );
      dest.parent.createSync(recursive: true);
      dest.writeAsStringSync(e.readAsStringSync());
    }
    final File lib = File(p.join(copy.path, 'lib', 'stamp.dart'));
    final String text = lib.readAsStringSync();
    final String added = hunk.added.join('\n');
    expect(text, contains(added));
    lib.writeAsStringSync(text.replaceFirst(added, hunk.removed.join('\n')));
    final List<File> files =
        copy.listSync(recursive: true).whereType<File>().toList()
          ..sort((File a, File b) => a.path.compareTo(b.path));
    return _Tree(
      copy.path,
      md5
          .convert(
            utf8.encode(
              files
                  .map(
                    (File f) =>
                        '${p.relative(f.path, from: copy.path)}\n'
                        '${f.readAsStringSync()}',
                  )
                  .join('\u0000'),
            ),
          )
          .toString(),
    );
  }
}

class _DartRunner implements StepTestRunner {
  final List<TestFailureKind> failures = <TestFailureKind>[];
  final List<String> stderrs = <String>[];

  @override
  Future<StepTestResult> run(String treePath, List<String> testFiles) async {
    final ProcessResult r = await Process.run(
      Platform.resolvedExecutable,
      <String>['run', ...testFiles],
      workingDirectory: treePath,
    );
    if (r.exitCode == 0) {
      return const StepTestResult.passed();
    }
    final String err = '${r.stderr}${r.stdout}';
    stderrs.add(err);
    final TestFailureKind kind = err.contains('Unhandled exception')
        ? TestFailureKind.assertion
        : TestFailureKind.compile;
    failures.add(kind);
    return StepTestResult.failed(kind);
  }
}

Directory _project(String lib, String testSource) {
  final Directory root = Directory.systemTemp.createTempSync('mut_proj_');
  File(p.join(root.path, 'lib', 'stamp.dart'))
    ..createSync(recursive: true)
    ..writeAsStringSync(lib);
  File(p.join(root.path, 'test', 'check.dart'))
    ..createSync(recursive: true)
    ..writeAsStringSync(testSource);
  File(p.join(root.path, '.dart_tool', 'package_config.json'))
    ..createSync(recursive: true)
    ..writeAsStringSync(
      jsonEncode(<String, Object?>{
        'configVersion': 2,
        'packages': <Object?>[
          <String, Object?>{
            'name': 'demo',
            'rootUri': '../',
            'packageUri': 'lib/',
          },
        ],
      }),
    );
  return root;
}

class _Outcome {
  _Outcome(this.verdicts, this.runner, this.hunks);

  final List<MutantVerdict> verdicts;
  final _DartRunner runner;
  final List<MutationHunk> hunks;

  List<MutationHunk> get survivors => <MutationHunk>[
    for (int i = 0; i < hunks.length; i++)
      if (verdicts[i] == MutantVerdict.survived) hunks[i],
  ];

  MutationRow get row => MutationRow(
    key: 'demo-01/mutation',
    hunksTried: hunks.length,
    survivors: survivors.length,
    seconds: 60,
  );
}

Future<_Outcome> _run(String testSource, {String diff = _kDiff}) async {
  final Directory root = _project(_kLib, testSource);
  final Directory scratch = Directory.systemTemp.createTempSync('mut_scratch_');
  addTearDown(() {
    root.deleteSync(recursive: true);
    scratch.deleteSync(recursive: true);
  });
  final List<MutationHunk> hunks = mutationHunks(diff);
  final _DartRunner runner = _DartRunner();
  final MutationGate gate = MutationGate(
    reverter: _FileReverter(root, scratch),
    runner: runner,
  );
  final List<MutantVerdict> verdicts = <MutantVerdict>[
    for (final MutationHunk h in hunks)
      await gate.check(h, testFiles: const <String>['test/check.dart']),
  ];
  return _Outcome(verdicts, runner, hunks);
}

void main() {
  test('a test asserting only isA DateTime survives the clock.now() revert '
      'and is flagged in the run notes', () async {
    final _Outcome o = await _run(_kWeakTest);

    expect(o.verdicts, <MutantVerdict>[MutantVerdict.survived]);
    expect(o.survivors.map((MutationHunk h) => h.added.single), <String>[
      '  final DateTime at = clock.now();',
    ]);
    expect(o.row.hunksTried, 1);
    expect(o.row.survivors, 1);
    expect(
      survivorsTable(<MutationRow>[o.row]),
      contains('| demo-01/mutation | 1 | 1 | 0 | 1.0 |'),
    );
  });

  test('a test pinning the clock is killed by its assertion, not by a '
      'compile error in the reverted tree', () async {
    final _Outcome o = await _run(_kStrongTest);

    expect(o.verdicts, <MutantVerdict>[MutantVerdict.killed]);
    expect(o.runner.failures, <TestFailureKind>[TestFailureKind.assertion]);
    expect(o.runner.stderrs.single, contains('stamp ignores the clock'));
    expect(o.survivors, isEmpty);
    expect(o.row.survivors, 0);
  });

  test('a reverted tree that does not compile is unbuildable, neither '
      'killed nor survived', () async {
    final _Outcome o = await _run(_kStrongTest, diff: _kBrokenDiff);

    expect(o.verdicts, <MutantVerdict>[MutantVerdict.unbuildable]);
    expect(o.runner.failures, <TestFailureKind>[TestFailureKind.compile]);
    expect(o.survivors, isEmpty);
  });
}
