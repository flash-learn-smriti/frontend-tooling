import 'package:agentctl/src/commands/polish.dart';
import 'package:test/test.dart';

Map<String, Object?> _snap(List<String> tests, int assertions) => {
  'tests': tests,
  'assertions': assertions,
};

void main() {
  group('snapshotRegressions', () {
    test('is empty when names and assertion counts hold', () {
      final s = {
        'a_test.dart': _snap(['test: x'], 3),
      };
      expect(
        snapshotRegressions(s, {
          'a_test.dart': _snap(['test: x'], 4),
        }),
        isEmpty,
      );
    });

    test('flags renamed, added, dropped assertions, deleted and new files', () {
      final before = {
        'a_test.dart': _snap(['test: x', 'test: y'], 3),
        'b_test.dart': _snap(['test: z'], 1),
      };
      final after = {
        'a_test.dart': _snap(['test: x', 'test: y2'], 2),
        'c_test.dart': _snap([], 0),
      };
      final out = snapshotRegressions(before, after);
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

  test('Diagnostic.parse reads machine format relative to the root', () {
    final d = Diagnostic.parse(
      'INFO|LINT|PREFER_FINAL_LOCALS|/r/packages/core/lib/a.dart|4|12|3|Local variables should be final.',
      '/r',
    )!;
    expect(
      '$d',
      'info prefer_final_locals packages/core/lib/a.dart:4 Local variables should be final.',
    );
    expect(Diagnostic.parse('Analyzing core...', '/r'), isNull);
  });
}
