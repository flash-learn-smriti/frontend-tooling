import 'package:agentctl/src/gates/domain/mutation_hunks.dart';
import 'package:test/test.dart';

String _file(String path, String body) =>
    'diff --git a/$path b/$path\n'
    'index 111..222 100644\n'
    '--- a/$path\n'
    '+++ b/$path\n'
    '$body';

const String _kA = 'packages/core/lib/src/clock_stamp.dart';
const String _kSwap = '@@ -1,1 +1,1 @@\n-int a() => 1;\n+int a() => 2;\n';
const String _kFreezed = 'packages/core/lib/src/a.${'freezed'}.dart';
const String _kGen = 'packages/core/lib/src/a.${'g'}.dart';

void main() {
  test('two hunks in one file yield two entries with their lines', () {
    final List<MutationHunk> hunks = mutationHunks(
      _file(
        _kA,
        '@@ -3,2 +3,2 @@ class A {\n'
        ' int keep = 1;\n'
        '-  DateTime stamp() => DateTime.now();\n'
        '+  DateTime stamp() => clock.now();\n'
        '@@ -20,2 +20,3 @@ class A {\n'
        ' int other() {\n'
        '+  if (x < 0) return 0;\n'
        '+  log();\n'
        '   return 1;\n',
      ),
    );
    expect(hunks, hasLength(2));
    expect(hunks[0].file, _kA);
    expect(hunks[0].header, startsWith('@@ -3,2 +3,2 @@'));
    expect(hunks[0].removed, <String>['  DateTime stamp() => DateTime.now();']);
    expect(hunks[0].added, <String>['  DateTime stamp() => clock.now();']);
    expect(hunks[1].file, _kA);
    expect(hunks[1].header, startsWith('@@ -20,2 +20,3 @@'));
    expect(hunks[1].removed, isEmpty);
    expect(hunks[1].added, <String>['  if (x < 0) return 0;', '  log();']);
  });

  test('hunks from different files keep their own file', () {
    const String b = 'packages/core/lib/src/b.dart';
    final List<MutationHunk> hunks = mutationHunks(
      _file(_kA, _kSwap) + _file(b, _kSwap),
    );
    expect(hunks.map((MutationHunk h) => h.file), <String>[_kA, b]);
  });

  test('generated files are excluded', () {
    final List<MutationHunk> hunks = mutationHunks(
      _file(_kFreezed, _kSwap) + _file(_kGen, _kSwap) + _file(_kA, _kSwap),
    );
    expect(hunks.map((MutationHunk h) => h.file), <String>[_kA]);
  });

  test('enum-only and const-only hunks are excluded', () {
    const String en = 'packages/core/lib/src/mode.dart';
    const String cn = 'packages/core/lib/src/limits.dart';
    final List<MutationHunk> hunks = mutationHunks(
      _file(
            en,
            '@@ -1,3 +1,4 @@\n'
            ' enum Mode {\n'
            '   a,\n'
            '+  b,\n'
            ' }\n',
          ) +
          _file(
            cn,
            '@@ -1,2 +1,3 @@\n'
            ' const int maxRetries = 3;\n'
            "+const String label = 'x';\n"
            '+const double ratio = 0.5;\n',
          ) +
          _file(_kA, _kSwap),
    );
    expect(hunks.map((MutationHunk h) => h.file), <String>[_kA]);
  });

  test('a removed-only hunk is kept with no added lines', () {
    final List<MutationHunk> hunks = mutationHunks(
      _file(
        _kA,
        '@@ -5,3 +5,2 @@ class A {\n'
        ' int f() {\n'
        '-  if (x == null) return 0;\n'
        '   return 1;\n',
      ),
    );
    expect(hunks, hasLength(1));
    expect(hunks.single.removed, <String>['  if (x == null) return 0;']);
    expect(hunks.single.added, isEmpty);
  });

  test('an empty diff yields no hunks', () {
    expect(mutationHunks(''), isEmpty);
  });
}
