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

const Set<String> _headerStops = <String>{'{', '}', ';', '='};

List<Declaration> declarationsIn(String source) {
  final _Scanner scanner = _Scanner(maskedCode(source))..scan();
  return scanner.out;
}

final class _Scanner {
  _Scanner(this.code);

  final String code;
  final List<Declaration> out = <Declaration>[];
  final List<_Body> bodies = <_Body>[];
  String? pendingType;
  bool pendingEnum = false;
  int pendingDepth = 0;
  int depth = 0;
  int annotation = -1;
  int annotationDepth = 0;
  bool declaratorList = false;

  void scan() {
    int start = 0;
    while (start < code.length) {
      final int end = _lineEnd(start);
      _scanLine(start, end);
      start = end + 1;
    }
  }

  int _lineEnd(int start) {
    final int end = code.indexOf('\n', start);
    return end < 0 ? code.length : end;
  }

  void _scanLine(int start, int end) {
    int i = _skipBlankRun(code, start, end);
    if (i < end && code[i] == '@') {
      if (annotation < 0) {
        annotation = i;
        annotationDepth = depth;
      }
      i = _afterAnnotations(code, i, end);
    }
    if (i < end) {
      _declareAt(i, end);
    }
    _consumeChars(start, end);
    _trackDeclaratorList(start, end);
  }

  int _currentDepth() => bodies.isEmpty ? 0 : bodies.last.depth;

  bool _inEnumBody() => bodies.isNotEmpty && bodies.last.constants;

  void _declareAt(int i, int end) {
    if (annotation >= 0 && depth > annotationDepth) {
      return;
    }
    final int from = annotation < 0 ? i : annotation;
    annotation = -1;
    final bool continuing = declaratorList;
    final String? owner = bodies.isEmpty ? null : bodies.last.name;
    if (pendingType != null || depth != _currentDepth()) {
      return;
    }
    final bool unnamed = _unnamedExtension.matchAsPrefix(code, i) != null;
    final Match? typeMatch = unnamed ? null : _typeDecl.matchAsPrefix(code, i);
    final String? typeName = unnamed ? _header(code, i) : typeMatch?[2];
    if (typeName != null) {
      _recordType(owner, typeName, typeMatch?[1], from);
    } else {
      _recordMember(i, end, from, owner, continuing);
    }
  }

  void _recordType(String? owner, String typeName, String? kind, int from) {
    out.add(
      Declaration(owner: owner, name: typeName, header: _header(code, from)),
    );
    if (kind == 'typedef') {
      return;
    }
    pendingType = typeName;
    pendingEnum = kind == 'enum';
    pendingDepth = depth;
  }

  void _recordMember(int i, int end, int from, String? owner, bool continuing) {
    final Match? m = _member.matchAsPrefix(code, i);
    final Match? constant = _inEnumBody()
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
      return;
    }
    if (m != null && (_isDeclaration(m) || (continuing && m[5] != '('))) {
      out.add(
        Declaration(
          owner: owner,
          name: _declaredName(m[4]!),
          header: _header(code, from),
        ),
      );
    }
  }

  void _consumeChars(int start, int end) {
    for (int k = start; k < end; k++) {
      final String c = code[k];
      if (_isOpener(c)) {
        _open(c);
      } else if (_isCloser(c)) {
        _close();
      } else if (c == ';') {
        _endStatement();
      }
    }
  }

  void _open(String c) {
    final String? opened = pendingType;
    if (c == '{' && opened != null && depth == pendingDepth) {
      bodies.add(_Body(opened, depth + 1, constants: pendingEnum));
      pendingType = null;
    }
    depth++;
  }

  void _close() {
    depth--;
    while (bodies.isNotEmpty && depth < bodies.last.depth) {
      bodies.removeLast();
    }
  }

  void _endStatement() {
    pendingType = null;
    if (bodies.isNotEmpty && depth == bodies.last.depth) {
      bodies.last.constants = false;
    }
  }

  void _trackDeclaratorList(int start, int end) {
    final String tail = code.substring(start, end).trimRight();
    if (tail.isNotEmpty) {
      declaratorList = tail.endsWith(',') && depth == _currentDepth();
    }
  }
}

bool _isOpener(String c) => c == '(' || c == '[' || c == '{';

bool _isCloser(String c) => c == ')' || c == ']' || c == '}';

bool _isOpenGroup(String c) => c == '(' || c == '[';

bool _isCloseGroup(String c) => c == ')' || c == ']';

int _afterAnnotations(String code, int at, int end) {
  int j = at;
  while (j < end && code[j] == '@') {
    j = _skipAnnotationName(code, j + 1, end);
    j = _skipBlankRun(code, j, end);
  }
  return j;
}

int _skipAnnotationName(String code, int from, int end) {
  int j = from;
  while (j < end && (_identChar.hasMatch(code[j]) || code[j] == '.')) {
    j++;
  }
  if (j < end && code[j] == '(') {
    return _skipArguments(code, j, end);
  }
  return j;
}

int _skipArguments(String code, int from, int end) {
  int parens = 0;
  int j = from;
  do {
    if (code[j] == '(') {
      parens++;
    } else if (code[j] == ')') {
      parens--;
    }
    j++;
  } while (parens > 0 && j < end);
  return j;
}

int _skipBlankRun(String code, int from, int end) {
  int j = from;
  while (j < end && (code[j] == ' ' || code[j] == '\t')) {
    j++;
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
    if (_isOpenGroup(c)) {
      paren++;
    } else if (_isCloseGroup(c)) {
      paren--;
    } else if (paren == 0 && _endsHeader(c, commaEnds)) {
      break;
    }
  }
  return _normalize(code.substring(from, j));
}

bool _endsHeader(String c, bool commaEnds) =>
    _headerStops.contains(c) || (commaEnds && c == ',');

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
