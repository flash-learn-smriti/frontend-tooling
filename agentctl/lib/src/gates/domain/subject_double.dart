import 'package:agentctl/src/core/dart_source.dart';

final class SubjectDouble {
  const SubjectDouble({required this.type, required this.line});

  final String type;
  final int line;
}

final RegExp _className = RegExp(r'\bclass\s+(\w+)');

final RegExp _implementsList = RegExp(r'\bimplements\s+(\w+(?:\s*,\s*\w+)*)');

final RegExp _doubleName = RegExp(r'^(?:Mock|Fake)(\w+)$');

final RegExp _blockComment = RegExp(r'/\*.*?\*/', dotAll: true);

const String _literal = r"""r?(?:'(?:\\.|[^'\\\n])*'|"(?:\\.|[^"\\\n])*")""";

final RegExp _stringLiteral = RegExp(_literal);

List<SubjectDouble> subjectDoubles(Set<String> subjects, String testSource) {
  if (subjects.isEmpty) {
    return const <SubjectDouble>[];
  }
  final String code = stripComments(
    testSource.replaceAllMapped(
      _blockComment,
      (Match m) => '\n' * '\n'.allMatches(m[0]!).length,
    ),
  ).replaceAllMapped(_stringLiteral, (Match m) => ' ' * m[0]!.length);

  final List<SubjectDouble> out = <SubjectDouble>[];
  final Set<String> seen = <String>{};
  void add(String type, int line) {
    if (subjects.contains(type) && seen.add('$type:$line')) {
      out.add(SubjectDouble(type: type, line: line));
    }
  }

  final List<String> lines = code.split('\n');
  for (int i = 0; i < lines.length; i++) {
    final int line = i + 1;
    final RegExpMatch? cls = _className.firstMatch(lines[i]);
    final String? doubled = cls == null
        ? null
        : _doubleName.firstMatch(cls[1]!)?[1];
    if (doubled != null) {
      add(doubled, line);
    }
    for (final RegExpMatch m in _implementsList.allMatches(lines[i])) {
      for (final String type in m[1]!.split(',')) {
        add(type.trim(), line);
      }
    }
  }
  return out;
}
