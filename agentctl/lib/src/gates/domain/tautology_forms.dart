import 'package:agentctl/src/core/dart_source.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';

String get tautologyDocs =>
    '${HostProfile.current.testingGuide ?? 'the testing guide'}#Tautologies';

final RegExp _selfComparison = RegExp(
  r'\bexpect\(\s*(\w+)\(([^()]*)\)\s*,\s*(\w+)\(([^()]*)\)\s*[,)]',
);

final RegExp _literal = RegExp(
  r"""r?(?:'(?:\\.|[^'\\\n])*'|"(?:\\.|[^"\\\n])*")""",
);

String? tautologyForm(String caseBody, Set<String> subjects) {
  if (subjects.isEmpty) {
    return null;
  }
  for (final RegExpMatch m in _selfComparison.allMatches(caseBody)) {
    if (subjects.contains(m[1]) &&
        m[1] == m[3] &&
        _squash(m[2]!) == _squash(m[4]!)) {
      return 'self-comparison';
    }
  }
  final RegExp reference = RegExp(
    '\\b(?:${subjects.map(RegExp.escape).join('|')})\\b',
  );
  return reference.hasMatch(caseBody) ? null : 'no-subject';
}

String? caseBodyOf(String testSource, String caseName) {
  final String stripped = stripComments(testSource);
  final String masked = stripped.replaceAllMapped(
    _literal,
    (Match m) => ' ' * m[0]!.length,
  );
  final String escaped = RegExp.escape(caseName);
  final RegExpMatch? head = RegExp(
    '\\btest(?:<[^(]*>)?\\s*\\(\\s*r?(?:\'$escaped\'|"$escaped")',
  ).firstMatch(stripped);
  if (head == null) {
    return null;
  }
  final int open = head.start + head[0]!.indexOf('(');
  return masked.substring(open, _closeParen(masked, open) + 1);
}

String _squash(String args) => args.replaceAll(RegExp(r'\s+'), '');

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
