import 'package:agentctl/src/core/layout/line_cap.dart';
import 'package:test/test.dart';

void main() {
  test('a 401-line file is reported (A11)', () {
    expect(lineCapIssues(<String, int>{'lib/src/a.dart': 401}), <String>[
      'lib/src/a.dart: 401 lines (cap 400)',
    ]);
  });

  test('a 400-line file passes (A11)', () {
    expect(lineCapIssues(<String, int>{'lib/src/a.dart': 400}), isEmpty);
  });

  test('a generated file over the cap is ignored (A11)', () {
    const String generated = 'lib/src/model.${'g'}.dart';
    expect(lineCapIssues(<String, int>{generated: 5000}), isEmpty);
  });
}
