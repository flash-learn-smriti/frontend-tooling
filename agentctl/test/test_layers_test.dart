import 'dart:io';

import 'package:test/test.dart';

const String _kNeedle =
    'chainRun'
    '(';

List<File> _tests(bool Function(String path) where) => <File>[
  for (final FileSystemEntity f in Directory('test').listSync(recursive: true))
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

// lint-allow: smriti/test-mirror — test-tree layout across every test file
void main() {
  test('no test outside test/e2e calls chainRun( except agentctl_codegen and trusted_root tests (A24)', () {
    final List<String> callers = <String>[
      for (final File f in _tests((String p) => !p.startsWith('test/e2e/')))
        if (f.readAsStringSync().contains(_kNeedle))
          f.path.replaceAll(r'\', '/'),
    ]..sort();
    expect(callers, <String>[
      'test/gates/domain/agentctl_codegen_test.dart',
      'test/workspace/domain/trusted_root_test.dart',
    ]);
  });

  test('test/e2e declares exactly twelve test cases (A24)', () {
    final int total = _tests((String p) => p.startsWith('test/e2e/'))
        .fold(0, (int n, File f) => n + _cases(f));
    expect(total, 12);
  });

  test('each test/e2e file declares its own test-case count (A24)', () {
    for (final File f in _tests((String p) => p.startsWith('test/e2e/'))) {
      expect(
        _cases(f),
        f.path.endsWith('gate_amend_test.dart')
            ? 2
            : f.path.endsWith('mutation_survivor_test.dart')
            ? 3
            : 1,
        reason: f.path,
      );
    }
  });
}
