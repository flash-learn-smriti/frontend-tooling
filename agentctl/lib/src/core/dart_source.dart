/// ponytail: Source readings are regex-based rather than parsed, so they are
/// only good enough for test files written in this repository's style.
library;

const String stubMarker = 'tdd-stub';

final RegExp _stubThrow = RegExp(
  r'''UnimplementedError\(\s*['"]tdd-stub['"]\s*\)''',
);

const String _literal = r"""r?(?:'(?:\\.|[^'\\\n])*'|"(?:\\.|[^"\\\n])*")""";

final RegExp _testCall = RegExp(
  r'\b(group|test|testWidgets|fuzzProperty|property|blocTest|goldenTest)(?:<[^(]*>)?\s*\(\s*'
  '((?:$_literal\\s*)+)',
);

final RegExp _piece = RegExp(_literal);

final RegExp _escape = RegExp(r"""\\([\\'"$])""");

/// ponytail: Interpolation such as `'$n items'` stays literal in a test name.
String _name(String literals) => <String>[
  for (final RegExpMatch m in _piece.allMatches(literals))
    if (m[0]!.startsWith('r'))
      m[0]!.substring(2, m[0]!.length - 1)
    else
      m[0]!
          .substring(1, m[0]!.length - 1)
          .replaceAllMapped(_escape, (Match e) => e[1]!),
].join();

final RegExp _assertion = RegExp(
  r'\b(expect|expectLater|verify|verifyNever|verifyInOrder|verifyZeroInteractions|check)\s*\(|\b(expect|verify|errors)\s*:',
);

final RegExp _ignore = RegExp(r'//\s*ignore(_for_file)?\s*:');

String stripComments(String src) => src
    .replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), '')
    .replaceAllMapped(
      RegExp(r'(^|[^:])//.*$', multiLine: true),
      (Match m) => m[1]!,
    );

List<String> testDeclarations(String src) => <String>[
  for (final RegExpMatch m in _testCall.allMatches(stripComments(src)))
    '${m[1]}: ${_name(m[2]!)}',
];

int assertionCount(String src) =>
    _assertion.allMatches(stripComments(src)).length;

int stubCount(String src) {
  final List<bool> code = _codeMask(src);
  return _stubThrow
      .allMatches(src)
      .where((RegExpMatch m) => code[m.start])
      .length;
}

final RegExp _identChar = RegExp(r'[\w$]');

/// ponytail: A `${…}` interpolation counts as part of its string.
List<bool> _codeMask(String src) {
  final List<bool> code = List<bool>.filled(src.length, true);
  int i = 0;
  while (i < src.length) {
    final int start = i;
    if (src.startsWith('//', i)) {
      i = _lineCommentEnd(src, i);
    } else if (src.startsWith('/*', i)) {
      i = _blockCommentEnd(src, i);
    } else if (src[i] == "'" || src[i] == '"') {
      i = _stringEnd(src, i);
    } else {
      i++;
      continue;
    }
    code.fillRange(start, i.clamp(start, src.length), false);
  }
  return code;
}

int _lineCommentEnd(String src, int start) {
  final int newline = src.indexOf('\n', start);
  return newline < 0 ? src.length : newline;
}

int _blockCommentEnd(String src, int start) {
  int depth = 0;
  int i = start;
  while (i < src.length) {
    if (src.startsWith('/*', i)) {
      depth++;
      i += 2;
    } else if (src.startsWith('*/', i)) {
      i += 2;
      depth--;
      if (depth == 0) {
        break;
      }
    } else {
      i++;
    }
  }
  return i;
}

int _stringEnd(String src, int start) {
  final String c = src[start];
  final String quote = src.startsWith(c * 3, start) ? c * 3 : c;
  final bool raw = _isRawStringStart(src, start);
  int i = start + quote.length;
  while (i < src.length && !src.startsWith(quote, i)) {
    if (quote.length == 1 && src[i] == '\n') {
      break;
    }
    final bool escaped = !raw && src[i] == r'\';
    i += escaped ? 2 : 1;
  }
  if (i > src.length) {
    i = src.length;
  }
  if (src.startsWith(quote, i)) {
    i += quote.length;
  }
  return i;
}

bool _isRawStringStart(String src, int quoteAt) {
  if (quoteAt == 0 || src[quoteAt - 1] != 'r') {
    return false;
  }
  return quoteAt < 2 || !_identChar.hasMatch(src[quoteAt - 2]);
}

/// ponytail: Judges one line at a time, so a line inside a multi-line string
/// has no context.
bool isIgnoreComment(String line) =>
    _ignore.allMatches(line).any((RegExpMatch m) {
      final String before = '${line.substring(0, m.start)} ';
      return _codeMask(before).last;
    });

bool isGenerated(String path) =>
    RegExp(r'\.(g|freezed|config|module|mocks|gr)\.dart$').hasMatch(path) ||
    RegExp(r'\.pb\w*\.dart$').hasMatch(path) ||
    path.contains('/lib/l10n/');

final RegExp _directive = RegExp(
  r'''^[ \t]*(?:import|export)\s+['"][^;]*;''',
  multiLine: true,
);

String withoutDirectives(String src) => src
    .replaceAll(_directive, '')
    .split('\n')
    .where((String line) => line.trim().isNotEmpty)
    .join('\n');

/// ponytail: Blanks comments and string literals to spaces, keeping offsets and newlines.
String maskedCode(String src) {
  final List<bool> code = _codeMask(src);
  return String.fromCharCodes(<int>[
    for (int i = 0; i < src.length; i++)
      if (code[i] || src.codeUnitAt(i) == 10) src.codeUnitAt(i) else 32,
  ]);
}
