import 'package:agentctl/src/workspace/domain/host_profile.dart';

String get assertionReasonsDocs =>
    '${HostProfile.current.testingGuide ?? 'the testing guide'}#Assertion reasons';

const String _setupReason = 'setup';

final RegExp _assertionCall = RegExp(
  r'\b(expect|expectLater|verify|verifyNever)\s*\(',
);

final RegExp _voidPrefix = RegExp(r'\bvoid\s+$');

final RegExp _reasonArg = RegExp(r'\breason\s*:');

final RegExp _commentReason = RegExp(r'[ \t]*//\s*reason:\s*([\w$]+)');

final RegExp _identChar = RegExp(r'[\w$]');

final RegExp _plainLiteral = RegExp(
  r"""r?(?:'(?:\\.|[^'\\\n$])*'|"(?:\\.|[^"\\\n$])*")""",
);

List<String> assertionReasonProblems(String testSource, Set<String> knownIds) {
  final String masked = _masked(testSource);
  final List<String> problems = <String>[];
  for (final RegExpMatch call in _assertionCall.allMatches(masked)) {
    if (_declares(masked, call.start)) {
      continue;
    }
    final String name = call[1]!;
    final int line = _lineOf(testSource, call.start);
    final int open = call.end - 1;
    final RegExpMatch? reason = _reasonIn(
      masked,
      open,
      _closeParen(masked, open),
    );
    if (reason == null) {
      final String? commentId = name.startsWith('verify')
          ? _commentReasonId(testSource, masked, open)
          : null;
      if (commentId == null) {
        problems.add('line $line: $name has no reason: argument');
      } else if (commentId != _setupReason && !knownIds.contains(commentId)) {
        problems.add(
          "line $line: $name cites reason id '$commentId' not in the brief",
        );
      }
      continue;
    }
    final Match? value = _plainLiteral.matchAsPrefix(
      testSource,
      _skipSpaces(testSource, reason.end),
    );
    if (value == null) {
      problems.add('line $line: $name reason is not a plain string literal');
      continue;
    }
    final String literal = value[0]!;
    final String id = literal.substring(
      literal.indexOf(RegExp('[\'"]')) + 1,
      literal.length - 1,
    );
    if (id != _setupReason && !knownIds.contains(id)) {
      problems.add("line $line: $name cites reason id '$id' not in the brief");
    }
  }
  return problems;
}

String? _commentReasonId(String source, String masked, int open) {
  int depth = 0;
  int i = open;
  while (i < masked.length) {
    final String c = masked[i];
    if (c == '(' || c == '[' || c == '{') {
      depth++;
    } else if (c == ')' || c == ']' || c == '}') {
      depth--;
    } else if (c == ';' && depth <= 0) {
      break;
    }
    i++;
  }
  if (i >= masked.length) {
    return null;
  }
  return _commentReason.matchAsPrefix(source, i + 1)?[1];
}

bool _declares(String masked, int start) =>
    _voidPrefix.hasMatch(masked.substring(start < 8 ? 0 : start - 8, start));

RegExpMatch? _reasonIn(String masked, int open, int close) {
  for (final RegExpMatch m in _reasonArg.allMatches(masked)) {
    if (m.start > open &&
        m.start < close &&
        _depth(masked, open, m.start) == 1) {
      return m;
    }
  }
  return null;
}

int _depth(String s, int from, int to) {
  int depth = 0;
  for (int i = from; i < to; i++) {
    if (s[i] == '(') {
      depth++;
    } else if (s[i] == ')') {
      depth--;
    }
  }
  return depth;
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

int _skipSpaces(String s, int from) {
  int i = from;
  while (i < s.length && RegExp(r'\s').hasMatch(s[i])) {
    i++;
  }
  return i;
}

int _lineOf(String src, int offset) =>
    '\n'.allMatches(src.substring(0, offset)).length + 1;

String _masked(String src) {
  final StringBuffer out = StringBuffer();
  int i = 0;
  while (i < src.length) {
    final int start = i;
    if (src.startsWith('//', i)) {
      i = src.indexOf('\n', i);
      if (i < 0) {
        i = src.length;
      }
    } else if (src.startsWith('/*', i)) {
      int depth = 0;
      while (i < src.length) {
        if (src.startsWith('/*', i)) {
          depth++;
          i += 2;
        } else if (src.startsWith('*/', i)) {
          i += 2;
          if (--depth == 0) {
            break;
          }
        } else {
          i++;
        }
      }
    } else if (src[i] == "'" || src[i] == '"') {
      final String quote = src.startsWith(src[i] * 3, i) ? src[i] * 3 : src[i];
      final bool raw =
          i > 0 &&
          src[i - 1] == 'r' &&
          (i < 2 || !_identChar.hasMatch(src[i - 2]));
      i += quote.length;
      while (i < src.length && !src.startsWith(quote, i)) {
        if (quote.length == 1 && src[i] == '\n') {
          break;
        }
        i += !raw && src[i] == r'\' ? 2 : 1;
      }
      if (src.startsWith(quote, i)) {
        i += quote.length;
      }
    } else {
      out.write(src[i]);
      i++;
      continue;
    }
    final int end = i.clamp(start, src.length);
    out.write(src.substring(start, end).replaceAll(RegExp(r'[^\n]'), ' '));
    i = end;
  }
  return out.toString();
}
