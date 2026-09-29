/// Cheap, static readings of Dart source used by the gates. Regex-based on
/// purpose: deterministic and fast, and good enough for test files written in
/// this repository's style.
library;

/// The marker every test-first stub throws. `green` fails while any remain.
const stubMarker = 'tdd-stub';

final _stubThrow = RegExp(r'''UnimplementedError\(\s*['"]tdd-stub['"]\s*\)''');

final _testCall = RegExp(
  r'''\b(group|test|testWidgets|blocTest(?:<[^>(]*>)?)\s*\(\s*r?(['"])((?:\\.|(?!\2).)*)\2''',
);

final _assertion = RegExp(
  r'\b(expect|expectLater|verify|verifyNever|verifyInOrder|verifyZeroInteractions|check)\s*\(|\b(expect|verify|errors)\s*:',
);

final _ignore = RegExp(r'//\s*ignore(_for_file)?\s*:');

/// Source with `//` and `/* */` comments removed (string contents are kept).
String stripComments(String src) => src
    .replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), '')
    .replaceAll(RegExp(r'(^|[^:])//.*$', multiLine: true), r'$1');

/// `group`/`test`/`testWidgets`/`blocTest` names in declaration order,
/// prefixed with the callee so renaming a group counts as a change.
List<String> testDeclarations(String src) => [
  for (final m in _testCall.allMatches(stripComments(src)))
    '${m[1]!.startsWith('blocTest') ? 'blocTest' : m[1]}: ${m[3]}',
];

/// Assertions in a test file: matcher calls plus `blocTest`'s `expect:`,
/// `verify:` and `errors:` arguments.
int assertionCount(String src) =>
    _assertion.allMatches(stripComments(src)).length;

int stubCount(String src) => _stubThrow.allMatches(src).length;

bool isIgnoreComment(String line) => _ignore.hasMatch(line);

/// Generated or localization output that no gate should judge.
bool isGenerated(String path) =>
    RegExp(r'\.(g|freezed|config|module|mocks|gr)\.dart$').hasMatch(path) ||
    RegExp(r'\.pb\w*\.dart$').hasMatch(path) ||
    path.contains('/lib/l10n/');
