import 'dart:io';

import 'package:test/test.dart';

final _needle =
    'chainRun'
    '(';

List<File> _tests(bool Function(String path) where) => [
  for (final f in Directory('test').listSync(recursive: true))
    if (f is File &&
        f.path.endsWith('_test.dart') &&
        !f.path.endsWith('test_layers_test.dart') &&
        where(f.path.replaceAll(r'\', '/')))
      f,
];

int _cases(File f) => RegExp(
  r'^\s*test\(',
  multiLine: true,
).allMatches(f.readAsStringSync()).length;

void main() {
  test('no test file outside test/e2e calls chainRun( but agentctl_codegen_test.dart and trusted_root_test.dart (A24)', () {
    final callers = [
      for (final f in _tests((p) => !p.startsWith('test/e2e/')))
        if (f.readAsStringSync().contains(_needle))
          f.path.replaceAll(r'\', '/'),
    ]..sort();
    expect(callers, [
      'test/gates/domain/agentctl_codegen_test.dart',
      'test/workspace/domain/trusted_root_test.dart',
    ]);
  });

  test('test/e2e declares exactly eight test cases (A24)', () {
    final total = _tests((p) => p.startsWith('test/e2e/'))
        .fold(0, (n, f) => n + _cases(f));
    expect(total, 8);
  });

  test(
    'each test/e2e file declares one test case, gate_amend_test.dart two (A24)',
    () {
      for (final f in _tests((p) => p.startsWith('test/e2e/'))) {
        expect(
          _cases(f),
          f.path.endsWith('gate_amend_test.dart') ? 2 : 1,
          reason: f.path,
        );
      }
    },
  );
}
