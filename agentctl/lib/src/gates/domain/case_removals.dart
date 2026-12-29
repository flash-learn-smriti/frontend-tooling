import 'package:agentctl/src/core/dart_source.dart';
import 'package:agentctl/src/gates/domain/refactor_cases.dart';

Set<String> casesIn(String? source) => source == null
    ? <String>{}
    : caseNames(<String, String>{'': source}).keys.toSet();

bool onlyRemovesCases(String? before, String? after, Set<String> removed) {
  if (before == null || after == null) {
    return false;
  }
  final Set<String> was = casesIn(before);
  final Set<String> now = casesIn(after);
  final Set<String> lost = was.difference(now);
  return now.difference(was).isEmpty &&
      lost.isNotEmpty &&
      lost.every(removed.contains) &&
      _onlyDeletesCases(before, after);
}

final RegExp _caseCall = RegExp(
  r'\b(?:test|testWidgets|fuzzProperty|property|blocTest|goldenTest)(?:<[^(]*>)?\s*\(',
);

final RegExp _groupCall = RegExp(r'\bgroup\s*\(');

final RegExp _hookCall = RegExp(
  r'\b(?:setUp|setUpAll|tearDown|tearDownAll)\s*\(',
);

final RegExp _bareCall = RegExp(
  r'(?:^|[;{}])\s*(?!(?:for|if|while|switch)\b)\w+(?:<[^(]*>)?\s*\(',
);

final RegExp _importCall = RegExp(r'\b(?:import|export)\s[^;]*;');

bool _onlyDeletesCases(String before, String after) {
  final String? kept = _withoutUnmatchedCases(before, after);
  if (kept == null) {
    return false;
  }
  final bool Function(String, String) drop = _droppableGroup(
    _groupNames(after),
  );
  final String left = _meaningful(
    _dropUnusedDecls(_withoutImports(_dropGroups(kept, drop)), after),
  );
  final String right = _meaningful(_withoutImports(_dropGroups(after, drop)));
  return left == right;
}

bool Function(String, String) _droppableGroup(Set<String> groups) =>
    (String body, String name) =>
        body.trim().isEmpty ||
        (!groups.contains(name) && !_runsSomething(body));

bool _runsSomething(String body) =>
    _caseCall.hasMatch(body) ||
    _bareCall.hasMatch(_cut(body, _spans(body, _hookCall)));

Set<String> _groupNames(String source) => <String>{
  for (final String d in testDeclarations(source))
    if (d.startsWith('group: ')) d.substring('group: '.length),
};

String? _withoutUnmatchedCases(String before, String after) {
  final List<String> pool = <String>[
    for (final (int, int) span in _spans(after, _caseCall))
      _flat(after.substring(span.$1, span.$2)),
  ];
  final List<(int, int)> drop = <(int, int)>[];
  for (final (int, int) span in _spans(before, _caseCall)) {
    if (!pool.remove(_flat(before.substring(span.$1, span.$2)))) {
      drop.add(span);
    }
  }
  return pool.isEmpty ? _cut(before, drop) : null;
}

List<(int, int)> _spans(String source, RegExp call) {
  final String code = maskedCode(source);
  final List<(int, int)> spans = <(int, int)>[];
  int end = 0;
  for (final RegExpMatch m in call.allMatches(code)) {
    if (m.start < end) {
      continue;
    }
    final int semi = code.indexOf(';', _closeAfter(code, m.end - 1));
    if (semi < 0) {
      continue;
    }
    spans.add((m.start, semi + 1));
    end = semi + 1;
  }
  return spans;
}

String _flat(String text) => text.replaceAll(RegExp(r'\s+'), ' ').trim();

String _cut(String source, List<(int, int)> spans) {
  final StringBuffer out = StringBuffer();
  int at = 0;
  for (final (int, int) span in spans) {
    out.write(source.substring(at, span.$1));
    at = span.$2;
  }
  out.write(source.substring(at));
  return out.toString();
}

int _closeAfter(String code, int open, [String o = '(', String c = ')']) {
  int depth = 0;
  for (int i = open; i < code.length; i++) {
    if (code[i] == o) {
      depth++;
    } else if (code[i] == c) {
      depth--;
      if (depth == 0) {
        return i + 1;
      }
    }
  }
  return code.length;
}

String _dropGroups(String source, bool Function(String, String) drop) {
  final String? next = _withoutFirstGroup(source, drop);
  return next == null ? source : _dropGroups(next, drop);
}

String? _withoutFirstGroup(String source, bool Function(String, String) drop) {
  final String code = maskedCode(source);
  for (final RegExpMatch m in _groupCall.allMatches(code)) {
    final int open = m.end - 1;
    final int close = _closeAfter(code, open);
    final int semi = code.indexOf(';', close);
    final int brace = code.indexOf('{', open);
    if (semi < 0 || brace < 0 || brace > close) {
      continue;
    }
    final int bodyEnd = _closeAfter(code, brace, '{', '}') - 1;
    final String body = code.substring(brace + 1, bodyEnd);
    final String name = _groupName(source.substring(m.start, semi + 1));
    if (drop(body, name)) {
      return source.replaceRange(m.start, semi + 1, '');
    }
  }
  return null;
}

String _groupName(String statement) {
  final List<String> decls = testDeclarations(statement);
  return decls.isEmpty ? '' : decls.first.replaceFirst('group: ', '');
}

String _withoutImports(String source) {
  final String code = maskedCode(source);
  return _cut(source, <(int, int)>[
    for (final RegExpMatch m in _importCall.allMatches(code)) (m.start, m.end),
  ]);
}

String _meaningful(String source) => <String>[
  for (final String line in source.split('\n'))
    if (line.trim().isNotEmpty && !line.trim().startsWith('//')) line.trim(),
].join('\n');

String _dropUnusedDecls(String source, String after) {
  final String afterCode = maskedCode(after);
  final List<String> lines = source.split('\n');
  final List<String> code = maskedCode(source).split('\n');
  final List<String> out = <String>[];
  int i = 0;
  while (i < lines.length) {
    final int end = _unusedDeclEnd(code, i, afterCode);
    if (end < 0) {
      out.add(lines[i]);
      i++;
    } else {
      i = end + 1;
    }
  }
  return out.join('\n');
}

int _unusedDeclEnd(List<String> lines, int i, String afterCode) {
  int start = i;
  while (start < lines.length && lines[start].startsWith('@')) {
    start++;
  }
  if (start >= lines.length || !_isTopDecl(lines[start])) {
    return -1;
  }
  final String? name = _declName(lines[start]);
  if (name == null ||
      name == 'main' ||
      RegExp('\\b$name\\b').hasMatch(afterCode)) {
    return -1;
  }
  for (int j = start; j < lines.length; j++) {
    if (_endsTopDecl(lines[j])) {
      return j;
    }
  }
  return -1;
}

bool _isTopDecl(String line) =>
    RegExp('^[A-Za-z_]').hasMatch(line) &&
    !RegExp(r'^(import|export|part|library)\b').hasMatch(line);

bool _endsTopDecl(String line) =>
    !line.startsWith(' ') &&
    (line.startsWith('}') || line.trimRight().endsWith(';'));

String? _declName(String line) {
  final String head = line.split(RegExp('[(={;]')).first;
  return RegExp(r'(\w+)\s*$').firstMatch(head)?.group(1);
}
