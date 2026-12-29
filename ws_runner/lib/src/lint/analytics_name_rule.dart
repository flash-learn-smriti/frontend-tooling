import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';

final RegExp _classHeader = RegExp(
  r'^[ \t]*(abstract\s+)?(?:(?:base|final|sealed|interface)\s+)*class\s+(\w+)([^{;]*)\{',
  multiLine: true,
);
final RegExp _mentionsExtends = RegExp('extends');
final RegExp _extends = RegExp(r'\bextends\s+(\w+)');
final RegExp _implements = RegExp(r'\bimplements\s+([^{]*)');
final RegExp _analyticsNamed = RegExp(r'\bAnalyticsNamed\b');
final RegExp _appLib = RegExp(r'^(apps|packages)/[^/]+/lib/.+\.dart$');
const Set<String> _roots = <String>{'Bloc', 'Cubit', 'BlocBase'};

bool _canOpenHeader(int c) =>
    c == 0x61 || c == 0x62 || c == 0x63 || c == 0x66 || c == 0x69 || c == 0x73;

bool _isLineBreak(int c) =>
    c == 0x0A || c == 0x0D || c == 0x2028 || c == 0x2029;

/// The matches of the class-header pattern in [src], found by trying it only
/// at the line starts whose first non-blank character can open a header.
List<RegExpMatch> classHeaderMatches(String src) {
  final List<RegExpMatch> found = <RegExpMatch>[];
  int from = 0;
  int i = 0;
  while (i < src.length) {
    final int firstChar = _skipBlanks(src, i);
    final RegExpMatch? m = i >= from && _canHeaderAt(src, firstChar)
        ? _classHeader.matchAsPrefix(src, i) as RegExpMatch?
        : null;
    if (m != null) {
      found.add(m);
      from = m.end;
    }
    i = _lineBreakFrom(src, m?.end ?? firstChar) + 1;
  }
  return found;
}

bool _canHeaderAt(String src, int index) =>
    index < src.length && _canOpenHeader(src.codeUnitAt(index));

int _skipBlanks(String src, int from) {
  int j = from;
  while (j < src.length && _isBlank(src.codeUnitAt(j))) {
    j++;
  }
  return j;
}

int _lineBreakFrom(String src, int from) {
  int j = from;
  while (j < src.length && !_isLineBreak(src.codeUnitAt(j))) {
    j++;
  }
  return j;
}

bool _isBlank(int c) => c == 0x20 || c == 0x09;

class _Decl {
  _Decl(
    this.path,
    this.name,
    this.isAbstract,
    this.header,
    this.start,
    this.source,
    this.bodyStart,
    this.bodyEnd,
  );
  final String path;
  final String name;
  final bool isAbstract;
  final String header;
  final int start;
  final String source;
  final int bodyStart;
  final int bodyEnd;

  late final int line = _lineAt(source, start);

  String get body => source.substring(bodyStart, bodyEnd);

  late final String? parent = _extends.firstMatch(header)?.group(1);
  bool get ownsInterface =>
      _analyticsNamed.hasMatch(_implements.firstMatch(header)?.group(1) ?? '');
}

/// `smriti/analytics-name`: every concrete bloc/cubit in `apps/*/lib` or
/// `packages/*/lib` implements `AnalyticsNamed` (itself or through a parent)
/// and returns its own class name from `analyticsName`. Text-level; the
/// `extends` chain is followed across files.
class AnalyticsNameRule extends LintRule {
  Map<String, List<LintViolation>> _byPath =
      const <String, List<LintViolation>>{};

  @override
  String get id => 'smriti/analytics-name';

  @override
  String get guide => 'docs/guides/state_management.md#Conventions';
  @override
  List<String> get covers => const <String>[
    'smriti/analytics-name',
    'AnalyticsNamed',
    'analyticsName',
  ];

  @override
  bool get crossFile => true;

  @override
  bool appliesTo(String path) => _appLib.hasMatch(path);

  @override
  bool mayReport(String path, String source) =>
      source.contains('extends') && source.contains('class');

  @override
  void prepare(Map<String, String> sources) {
    _byPath = <String, List<LintViolation>>{};
    for (final _Decl d in _unnamed(sources)) {
      (_byPath[d.path] ??= <LintViolation>[]).add(
        violation(
          d.path,
          d.line,
          '${d.name} needs `implements AnalyticsNamed` and '
          "`analyticsName => '${d.name}'`",
        ),
      );
    }
  }

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) => _byPath[path] ?? const <LintViolation>[];
}

int _lineAt(String source, int offset) {
  int line = 1;
  int at = source.indexOf('\n');
  while (at >= 0 && at < offset) {
    line++;
    at = source.indexOf('\n', at + 1);
  }
  return line;
}

List<_Decl> _unnamed(Map<String, String> sourcesByPath) {
  final List<_Decl> decls = _declarations(sourcesByPath);
  final Map<String, _Decl> byName = <String, _Decl>{
    for (final _Decl d in decls) d.name: d,
  };
  final Set<String> collected = _blocCollected(decls);
  return <_Decl>[
    for (final _Decl d in decls)
      if (collected.contains(d.name) && _isUnnamed(d, byName)) d,
  ];
}

List<_Decl> _declarations(Map<String, String> sourcesByPath) {
  final List<_Decl> decls = <_Decl>[];
  for (final MapEntry<String, String> e in sourcesByPath.entries) {
    if (_mentionsExtends.hasMatch(e.value)) {
      decls.addAll(_declarationsIn(e.key, e.value));
    }
  }
  return decls;
}

List<_Decl> _declarationsIn(String path, String src) {
  final List<RegExpMatch> matches = classHeaderMatches(src);
  final List<_Decl> decls = <_Decl>[];
  for (int i = 0; i < matches.length; i++) {
    final RegExpMatch m = matches[i];
    final int end = i + 1 < matches.length ? matches[i + 1].start : src.length;
    decls.add(
      _Decl(
        path,
        m.group(2)!,
        m.group(1) != null,
        m.group(3)!,
        m.start,
        src,
        m.end,
        end,
      ),
    );
  }
  return decls;
}

Set<String> _blocCollected(List<_Decl> decls) {
  final Set<String> collected = <String>{};
  bool grew = true;
  while (grew) {
    grew = false;
    for (final _Decl d in decls) {
      if (_extendsBloc(d, collected) && collected.add(d.name)) {
        grew = true;
      }
    }
  }
  return collected;
}

bool _extendsBloc(_Decl d, Set<String> collected) {
  final String? parent = d.parent;
  return parent != null &&
      !collected.contains(d.name) &&
      (_roots.contains(parent) || collected.contains(parent));
}

bool _isUnnamed(_Decl d, Map<String, _Decl> byName) =>
    !d.isAbstract && (!_isNamed(d, byName) || !_returnsOwnName(d));

bool _returnsOwnName(_Decl d) =>
    d.body.contains('analyticsName') &&
    RegExp(
      '\\bget\\s+analyticsName\\s*(?:=>|\\{\\s*return)\\s*[\'"]${d.name}[\'"]',
    ).hasMatch(d.body);

bool _isNamed(_Decl d, Map<String, _Decl> byName) =>
    _implementsInterface(d, byName, <String>{d.name});

bool _implementsInterface(
  _Decl d,
  Map<String, _Decl> byName,
  Set<String> seen,
) {
  if (d.ownsInterface) {
    return true;
  }
  final _Decl? parent = d.parent == null ? null : byName[d.parent];
  if (parent == null || !seen.add(parent.name)) {
    return false;
  }
  return _implementsInterface(parent, byName, seen);
}
