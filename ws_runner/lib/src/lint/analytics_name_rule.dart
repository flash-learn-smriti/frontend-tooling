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
  final int length = src.length;
  int from = 0;
  int i = 0;
  while (i < length) {
    int j = i;
    while (j < length) {
      final int c = src.codeUnitAt(j);
      if (c != 0x20 && c != 0x09) {
        break;
      }
      j++;
    }
    if (i >= from && j < length && _canOpenHeader(src.codeUnitAt(j))) {
      final RegExpMatch? m = _classHeader.matchAsPrefix(src, i) as RegExpMatch?;
      if (m != null) {
        found.add(m);
        from = m.end;
        j = m.end;
      }
    }
    while (j < length && !_isLineBreak(src.codeUnitAt(j))) {
      j++;
    }
    i = j + 1;
  }
  return found;
}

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
  final List<_Decl> decls = <_Decl>[];
  for (final MapEntry<String, String> e in sourcesByPath.entries) {
    final String src = e.value;
    if (!_mentionsExtends.hasMatch(src)) {
      continue;
    }
    final List<RegExpMatch> matches = classHeaderMatches(src);
    for (int i = 0; i < matches.length; i++) {
      final RegExpMatch m = matches[i];
      final int end = i + 1 < matches.length
          ? matches[i + 1].start
          : src.length;
      decls.add(
        _Decl(
          e.key,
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
  }

  final Map<String, _Decl> byName = <String, _Decl>{
    for (final _Decl d in decls) d.name: d,
  };
  final Set<String> collected = <String>{};
  bool grew = true;
  while (grew) {
    grew = false;
    for (final _Decl d in decls) {
      final String? parent = d.parent;
      if (parent == null || collected.contains(d.name)) {
        continue;
      }
      if (_roots.contains(parent) || collected.contains(parent)) {
        collected.add(d.name);
        grew = true;
      }
    }
  }

  bool named(_Decl d, Set<String> seen) {
    if (d.ownsInterface) {
      return true;
    }
    final String? parent = d.parent;
    final _Decl? pd = parent == null ? null : byName[parent];
    if (pd == null || !seen.add(pd.name)) {
      return false;
    }
    return named(pd, seen);
  }

  return <_Decl>[
    for (final _Decl d in decls)
      if (collected.contains(d.name) &&
          !d.isAbstract &&
          (!named(d, <String>{d.name}) ||
              !d.body.contains('analyticsName') ||
              !RegExp(
                '\\bget\\s+analyticsName\\s*(?:=>|\\{\\s*return)\\s*[\'"]${d.name}[\'"]',
              ).hasMatch(d.body)))
        d,
  ];
}
