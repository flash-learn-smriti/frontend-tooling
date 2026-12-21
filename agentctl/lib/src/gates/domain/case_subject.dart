import 'package:agentctl/src/core/dart_source.dart';

final RegExp _call = RegExp(
  r'\b(group|test|testWidgets|fuzzProperty|property|blocTest)(?:<[^(]*>)?\s*\(',
);

final RegExp _caseName = RegExp(
  r"""\s*r?(?:'((?:\\.|[^'\\\n])*)'|"((?:\\.|[^"\\\n])*)")""",
);

const String _literal = r"""r?(?:'(?:\\.|[^'\\\n])*'|"(?:\\.|[^"\\\n])*")""";

final RegExp _stringLiteral = RegExp(_literal);

final RegExp _declaredName = RegExp(r'(\w+)\s*[(=]');

final class _Call {
  const _Call({
    required this.kind,
    required this.start,
    required this.end,
    required this.name,
  });

  final String kind;
  final int start;
  final int end;
  final String? name;

  bool get isGroup => kind == 'group';
}

List<String> casesWithoutSubject(Set<String> subjects, String testSource) {
  if (subjects.isEmpty) {
    return const <String>[];
  }
  final String stripped = stripComments(testSource);
  final String masked = stripped.replaceAllMapped(
    _stringLiteral,
    (Match m) => ' ' * m[0]!.length,
  );
  final List<_Call> calls = _calls(masked, stripped);
  final List<(int, int)> blocks = _blocks(masked);
  final RegExp touch = _touchPattern(
    subjects,
    _topLevelNames(masked, subjects),
  );

  return <String>[
    for (final _Call c in calls)
      if (!c.isGroup &&
          c.name != null &&
          !_covered(c, calls, blocks, masked, touch))
        c.name!,
  ];
}

List<_Call> _calls(String masked, String stripped) => <_Call>[
  for (final RegExpMatch m in _call.allMatches(masked))
    _Call(
      kind: m[1]!,
      start: m.start,
      end: _closeParen(masked, m.end - 1),
      name: _name(stripped, m.end),
    ),
];

String? _name(String stripped, int at) {
  final Match? m = _caseName.matchAsPrefix(stripped, at);
  return m == null ? null : m[1] ?? m[2];
}

int _closeParen(String s, int open) {
  int depth = 0;
  for (int i = open; i < s.length; i++) {
    if (s[i] == '(') {
      depth++;
    } else if (s[i] == ')') {
      depth--;
      if (depth == 0) {
        return i;
      }
    }
  }
  return s.length - 1;
}

List<(int, int)> _blocks(String s) {
  final List<int> stack = <int>[];
  final List<(int, int)> out = <(int, int)>[];
  for (int i = 0; i < s.length; i++) {
    if (s[i] == '{') {
      stack.add(i);
    } else if (s[i] == '}' && stack.isNotEmpty) {
      out.add((stack.removeLast(), i));
    }
  }
  return out;
}

Set<String> _topLevelNames(String masked, Set<String> subjects) {
  final RegExp subject = RegExp(
    '\\b(?:${subjects.map(RegExp.escape).join('|')})\\b',
  );
  final Set<String> names = <String>{};
  void segment(String text) {
    if (!subject.hasMatch(text) || _call.hasMatch(text)) {
      return;
    }
    for (final RegExpMatch m in _declaredName.allMatches(text)) {
      names.add(m[1]!);
    }
  }

  int depth = 0;
  int from = 0;
  for (int i = 0; i < masked.length; i++) {
    final String c = masked[i];
    if (c == '{') {
      depth++;
    } else if (c == '}') {
      depth--;
      if (depth == 0) {
        segment(masked.substring(from, i + 1));
        from = i + 1;
      }
    } else if (c == ';' && depth == 0) {
      segment(masked.substring(from, i + 1));
      from = i + 1;
    }
  }
  return names;
}

RegExp _touchPattern(Set<String> subjects, Set<String> names) => RegExp(
  '\\b(?:${<String>{...subjects, ...names}.map(RegExp.escape).join('|')})\\b',
);

bool _covered(
  _Call c,
  List<_Call> calls,
  List<(int, int)> blocks,
  String masked,
  RegExp touch,
) {
  if (touch.hasMatch(masked.substring(c.start, c.end + 1))) {
    return true;
  }
  for (final (int open, int close) in blocks) {
    if (open < c.start &&
        c.start < close &&
        touch.hasMatch(_ownText(masked, calls, open + 1, close))) {
      return true;
    }
  }
  return false;
}

String _ownText(String s, List<_Call> calls, int from, int to) {
  final StringBuffer out = StringBuffer();
  int at = from;
  for (final _Call call in calls) {
    if (call.start < at || call.start >= to) {
      continue;
    }
    out.write(s.substring(at, call.start));
    at = call.end + 1;
  }
  out.write(s.substring(at, to));
  return out.toString();
}
