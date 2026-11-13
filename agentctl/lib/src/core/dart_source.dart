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

/// Stub throws in code: a prompt string or comment that quotes the marker
/// doesn't count.
int stubCount(String src) {
  final code = _codeMask(src);
  return _stubThrow.allMatches(src).where((m) => code[m.start]).length;
}

final _identChar = RegExp(r'[\w$]');

/// Per offset of [src]: true in code, false inside a comment or a string
/// literal. ponytail: a `${…}` interpolation counts as part of its string.
List<bool> _codeMask(String src) {
  final code = List.filled(src.length, true);
  var i = 0;
  while (i < src.length) {
    final start = i;
    final c = src[i];
    if (src.startsWith('//', i)) {
      i = src.indexOf('\n', i);
      if (i < 0) i = src.length;
    } else if (src.startsWith('/*', i)) {
      var depth = 0;
      while (i < src.length) {
        if (src.startsWith('/*', i)) {
          depth++;
          i += 2;
        } else if (src.startsWith('*/', i)) {
          i += 2;
          if (--depth == 0) break;
        } else {
          i++;
        }
      }
    } else if (c == "'" || c == '"') {
      final raw =
          i > 0 &&
          src[i - 1] == 'r' &&
          (i < 2 || !_identChar.hasMatch(src[i - 2]));
      final quote = src.startsWith(c * 3, i) ? c * 3 : c;
      i += quote.length;
      while (i < src.length && !src.startsWith(quote, i)) {
        if (quote.length == 1 && src[i] == '\n') break;
        i += !raw && src[i] == r'\' ? 2 : 1;
      }
      if (src.startsWith(quote, i)) i += quote.length;
    } else {
      i++;
      continue;
    }
    code.fillRange(start, i.clamp(start, src.length), false);
  }
  return code;
}

/// An ignore comment, not one quoted in a string literal. ponytail: it judges
/// one line, so a line inside a multi-line string has no context.
bool isIgnoreComment(String line) => _ignore.allMatches(line).any((m) {
  final before = '${line.substring(0, m.start)} ';
  return _codeMask(before).last;
});

/// Generated or localization output that no gate should judge.
bool isGenerated(String path) =>
    RegExp(r'\.(g|freezed|config|module|mocks|gr)\.dart$').hasMatch(path) ||
    RegExp(r'\.pb\w*\.dart$').hasMatch(path) ||
    path.contains('/lib/l10n/');

final _directive = RegExp(
  r'''^[ \t]*(?:import|export)\s+['"][^;]*;''',
  multiLine: true,
);

/// [src] without its `import`/`export` directives (`show`/`hide` lines
/// included) and blank lines: what an edit that only repoints imports leaves
/// unchanged.
String withoutDirectives(String src) => src
    .replaceAll(_directive, '')
    .split('\n')
    .where((line) => line.trim().isNotEmpty)
    .join('\n');
