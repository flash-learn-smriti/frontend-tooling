import 'package:agentctl/src/core/dart_source.dart';

final class Declaration {
  const Declaration({
    required this.owner,
    required this.name,
    required this.header,
  });

  final String? owner;
  final String name;
  final String header;
}

typedef DeclKey = (String?, String);

final class _Body {
  _Body(this.name, this.depth, {this.constants = false});

  final String name;
  final int depth;
  bool constants;
}

const String _modifiers =
    r'((?:(?:static|final|const|late|external|abstract|covariant|override|factory|required)\s+)*)';

String _balanced(int depth) {
  if (depth == 0) {
    return r'[^(){}\[\];=]*';
  }
  final String inner = _balanced(depth - 1);
  return '(?:[^(){}\\[\\];=]|\\($inner\\)|\\{$inner\\}|\\[$inner\\])*';
}

final String _type = () {
  final String b = _balanced(3);
  final String group = '\\($b\\)';
  const String keywords =
      r'(?!(?:return|await|throw|else|yield|new|case|assert|if|for|while|switch|do|get|set|library|part|import|export)\b)';
  final String named = '$keywords[A-Za-z_\$][\\w\$]*(?:<$b>)?\\??';
  final String record = '$group\\??';
  final String function =
      '(?:(?:$named|$record)\\s+)?Function\\s*(?:<$b>)?\\s*$group\\??';
  return '(?:$function|$named|$record)';
}();

final RegExp _typeDecl = RegExp(
  r'(?:(?:abstract|base|final|sealed|interface|mixin|static|augment)\s+)*'
  r'(class|mixin|enum|extension\s+type|extension|typedef)\s+([A-Za-z_$][\w$]*)',
);

final RegExp _unnamedExtension = RegExp(r'extension\s*(?:<[^{;]*?>)?\s+on\b');

const String _operator =
    r'operator\s*(?:\[\]=?|[<>=!]=?|<<|>>>?|~/?|[-+*/%|^&])';

final RegExp _member = RegExp(
  '$_modifiers(?:($_type)\\s+)?((?:get|set)\\s+)?'
  '($_operator|[A-Za-z_\$][\\w\$]*)\\s*(?:<[^>\\n]*>)?\\s*([({=;,])',
);

final RegExp _enumConstant = RegExp(
  r'([A-Za-z_$][\w$]*)\s*(?:<[^()]*>)?\s*(?:\(|,|;|$)',
);

final RegExp _identChar = RegExp(r'[\w$]');

final RegExp _operatorSpace = RegExp(r'^operator\s*(?=[^\w\s(])');

List<Declaration> declarationsIn(String source) {
  final String code = maskedCode(source);
  final List<Declaration> out = <Declaration>[];
  final List<_Body> bodies = <_Body>[];
  String? pendingType;
  bool pendingEnum = false;
  int pendingDepth = 0;
  int depth = 0;
  int annotation = -1;
  bool declaratorList = false;
  int start = 0;
  while (start < code.length) {
    int end = code.indexOf('\n', start);
    if (end < 0) {
      end = code.length;
    }
    int i = start;
    while (i < end && (code[i] == ' ' || code[i] == '\t')) {
      i++;
    }
    if (i < end && code[i] == '@') {
      annotation = annotation < 0 ? i : annotation;
      i = _afterAnnotations(code, i, end);
    }
    if (i < end) {
      final int from = annotation < 0 ? i : annotation;
      annotation = -1;
      final bool continuing = declaratorList;
      final String? owner = bodies.isEmpty ? null : bodies.last.name;
      final bool member = bodies.isEmpty
          ? depth == 0
          : depth == bodies.last.depth;
      if (member && pendingType == null) {
        final bool unnamed = _unnamedExtension.matchAsPrefix(code, i) != null;
        final Match? typeMatch = unnamed
            ? null
            : _typeDecl.matchAsPrefix(code, i);
        final String? typeName = unnamed ? _header(code, i) : typeMatch?[2];
        final String? typeKind = typeMatch?[1];
        if (typeName != null) {
          out.add(
            Declaration(
              owner: owner,
              name: typeName,
              header: _header(code, from),
            ),
          );
          if (typeKind != 'typedef') {
            pendingType = typeName;
            pendingEnum = typeKind == 'enum';
            pendingDepth = depth;
          }
        } else {
          final Match? m = _member.matchAsPrefix(code, i);
          final Match? constant = bodies.isNotEmpty && bodies.last.constants
              ? _enumConstant.matchAsPrefix(code.substring(0, end), i)
              : null;
          if (constant != null) {
            out.add(
              Declaration(
                owner: owner,
                name: constant[1]!,
                header: _header(code, from, commaEnds: true),
              ),
            );
          } else if (m != null &&
              (_isDeclaration(m) || (continuing && m[5] != '('))) {
            out.add(
              Declaration(
                owner: owner,
                name: _declaredName(m[4]!),
                header: _header(code, from),
              ),
            );
          }
        }
      }
    }
    for (int k = start; k < end; k++) {
      final String c = code[k];
      if (c == '(' || c == '[' || c == '{') {
        final String? opened = pendingType;
        if (c == '{' && opened != null && depth == pendingDepth) {
          bodies.add(_Body(opened, depth + 1, constants: pendingEnum));
          pendingType = null;
        }
        depth++;
      } else if (c == ')' || c == ']' || c == '}') {
        depth--;
        while (bodies.isNotEmpty && depth < bodies.last.depth) {
          bodies.removeLast();
        }
      } else if (c == ';') {
        pendingType = null;
        if (bodies.isNotEmpty && depth == bodies.last.depth) {
          bodies.last.constants = false;
        }
      }
    }
    final String tail = code.substring(start, end).trimRight();
    if (tail.isNotEmpty) {
      declaratorList =
          tail.endsWith(',') &&
          depth == (bodies.isEmpty ? 0 : bodies.last.depth);
    }
    start = end + 1;
  }
  return out;
}

int _afterAnnotations(String code, int at, int end) {
  int j = at;
  while (j < end && code[j] == '@') {
    j++;
    while (j < end && (_identChar.hasMatch(code[j]) || code[j] == '.')) {
      j++;
    }
    if (j < end && code[j] == '(') {
      int parens = 0;
      do {
        if (code[j] == '(') {
          parens++;
        } else if (code[j] == ')') {
          parens--;
        }
        j++;
      } while (parens > 0 && j < end);
    }
    while (j < end && (code[j] == ' ' || code[j] == '\t')) {
      j++;
    }
  }
  return j;
}

bool _isDeclaration(Match m) {
  if (m[4] == 'Function') {
    return false;
  }
  final bool hasType = m[2] != null;
  final bool hasAccessor = m[3] != null;
  if (m[5] == '(') {
    return hasType || hasAccessor;
  }
  return hasType || hasAccessor || m[1]!.isNotEmpty;
}

String _declaredName(String raw) =>
    raw.replaceFirst(_operatorSpace, 'operator ');

/// ponytail: Headers are read from maskedCode, so a literal's contents (a string
/// in a default value or a type argument) never tell two headers apart.
String _header(String code, int from, {bool commaEnds = false}) {
  int paren = 0;
  int j = from;
  for (; j < code.length; j++) {
    final String c = code[j];
    if (c == '(' || c == '[') {
      paren++;
    } else if (c == ')' || c == ']') {
      paren--;
    } else if (paren == 0 &&
        (c == '{' || c == ';' || c == '=' || (commaEnds && c == ','))) {
      break;
    }
  }
  return _normalize(code.substring(from, j));
}

String _normalize(String raw) => raw
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim()
    .replaceFirst(RegExp(r'\s+(?:async\*?|sync\*)$'), '')
    .replaceAllMapped(RegExp(r'([(\[{<])\s+'), (Match m) => m[1]!)
    .replaceAllMapped(RegExp(r'\s+([)\]}>])'), (Match m) => m[1]!)
    .replaceAllMapped(RegExp(r',\s*([)\]}>])'), (Match m) => m[1]!);

bool declares(String source, String name) =>
    declarationsIn(source).any((Declaration d) => d.name == name);

bool declaresTopLevel(String source, String name) =>
    declarationsIn(source)
        .any((Declaration d) => d.owner == null && d.name == name);

bool declaresKey(String source, DeclKey key) =>
    declarationsIn(source)
        .any((Declaration d) => d.owner == key.$1 && d.name == key.$2);

Map<DeclKey, String> headerIndex(Map<String, String> sources) {
  final Map<DeclKey, String> out = <DeclKey, String>{};
  for (final String path in sources.keys.toList()..sort()) {
    for (final Declaration d in declarationsIn(sources[path]!)) {
      out.putIfAbsent((d.owner, d.name), () => d.header);
    }
  }
  return out;
}

List<DeclKey> stubKeys(String stubs) => <DeclKey>[
  for (final Declaration d in declarationsIn(stubs)) (d.owner, d.name),
];
