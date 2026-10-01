/// Cheap, static readings of Dart source used by the gates. Regex-based on
/// purpose: deterministic and fast, and good enough for test files written in
/// this repository's style.
library;

/// The marker every test-first stub throws. `green` fails while any remain.
const stubMarker = 'tdd-stub';

final _stubThrow = RegExp(r'''UnimplementedError\(\s*['"]tdd-stub['"]\s*\)''');

/// One single-line string literal, raw or not, in either quote style.
const _literal = r"""r?(?:'(?:\\.|[^'\\\n])*'|"(?:\\.|[^"\\\n])*")""";

/// A test call and its name: adjacent literals (`'a ' 'b'`) the formatter
/// splits a long name into.
final _testCall = RegExp(
  r'\b(group|test|testWidgets|fuzzProperty|property|blocTest)(?:<[^(]*>)?\s*\(\s*'
  '((?:$_literal\\s*)+)',
);

final _piece = RegExp(_literal);

final _escape = RegExp(r"""\\([\\'"$])""");

/// A test name as the runner reports it: pieces joined, quotes, `\` and `$`
/// unescaped. ponytail: interpolation (`'$n items'`) stays literal.
String _name(String literals) => [
  for (final m in _piece.allMatches(literals))
    if (m[0]!.startsWith('r'))
      m[0]!.substring(2, m[0]!.length - 1)
    else
      m[0]!
          .substring(1, m[0]!.length - 1)
          .replaceAllMapped(_escape, (e) => e[1]!),
].join();

final _assertion = RegExp(
  r'\b(expect|expectLater|verify|verifyNever|verifyInOrder|verifyZeroInteractions|check)\s*\(|\b(expect|verify|errors)\s*:',
);

final _ignore = RegExp(r'//\s*ignore(_for_file)?\s*:');

/// Source with `//` and `/* */` comments removed (string contents are kept).
String stripComments(String src) => src
    .replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), '')
    .replaceAll(RegExp(r'(^|[^:])//.*$', multiLine: true), r'$1');

/// `group`/`test`/`testWidgets`/`blocTest`/`fuzzProperty`/`property` names in
/// declaration order, prefixed with the callee so renaming a group counts as a
/// change.
List<String> testDeclarations(String src) => [
  for (final m in _testCall.allMatches(stripComments(src)))
    '${m[1]}: ${_name(m[2]!)}',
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
