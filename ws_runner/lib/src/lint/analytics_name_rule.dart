import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';

final RegExp _classHeader = RegExp(
  r'^[ \t]*(abstract\s+)?(?:(?:base|final|sealed|interface)\s+)*class\s+(\w+)([^{;]*)\{',
  multiLine: true,
);
final RegExp _extends = RegExp(r'\bextends\s+(\w+)');
final RegExp _implements = RegExp(r'\bimplements\s+([^{]*)');
final RegExp _analyticsNamed = RegExp(r'\bAnalyticsNamed\b');
final RegExp _appLib = RegExp(r'^(apps|packages)/[^/]+/lib/.+\.dart$');
const Set<String> _roots = <String>{'Bloc', 'Cubit', 'BlocBase'};

class _Decl {
  _Decl(
    this.path,
    this.name,
    this.isAbstract,
    this.header,
    this.line,
    this.source,
    this.bodyStart,
    this.bodyEnd,
  );
  final String path;
  final String name;
  final bool isAbstract;
  final String header;
  final int line;
  final String source;
  final int bodyStart;
  final int bodyEnd;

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

List<_Decl> _unnamed(Map<String, String> sourcesByPath) {
  final List<_Decl> decls = <_Decl>[];
  for (final MapEntry<String, String> e in sourcesByPath.entries) {
    final String src = e.value;
    if (!src.contains('extends')) {
      continue;
    }
    final List<RegExpMatch> matches = _classHeader.allMatches(src).toList();
    int line = 1;
    int counted = 0;
    for (int i = 0; i < matches.length; i++) {
      final RegExpMatch m = matches[i];
      final int end = i + 1 < matches.length
          ? matches[i + 1].start
          : src.length;
      for (; counted < m.start; counted++) {
        if (src.codeUnitAt(counted) == 0x0A) {
          line++;
        }
      }
      decls.add(
        _Decl(
          e.key,
          m.group(2)!,
          m.group(1) != null,
          m.group(3)!,
          line,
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
