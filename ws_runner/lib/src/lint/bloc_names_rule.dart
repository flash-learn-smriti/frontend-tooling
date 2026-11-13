import 'dart:io';

import 'package:path/path.dart' as p;

final _classHeader = RegExp(
  r'^[ \t]*(abstract\s+)?(?:(?:base|final|sealed|interface)\s+)*class\s+(\w+)([^{;]*)\{',
  multiLine: true,
);
final _extends = RegExp(r'\bextends\s+(\w+)');
final _implements = RegExp(r'\bimplements\s+([^{]*)');
const _roots = {'Bloc', 'Cubit', 'BlocBase'};

class _Decl {
  _Decl(
    this.path,
    this.name,
    this.isAbstract,
    this.header,
    this.line,
    this.body,
  );
  final String path;
  final String name;
  final bool isAbstract;
  final String header;
  final int line;
  final String body;

  String? get parent => _extends.firstMatch(header)?.group(1);
  bool get ownsInterface =>
      RegExp(r'\bAnalyticsNamed\b')
          .hasMatch(_implements.firstMatch(header)?.group(1) ?? '');
}

/// `<path>:<line> <ClassName>` for each concrete bloc/cubit without its own
/// [AnalyticsNamed] name, sorted. Text-level: no analyzer.
List<String> blocNameViolations(Map<String, String> sourcesByPath) {
  final decls = <_Decl>[];
  for (final e in sourcesByPath.entries) {
    final src = e.value;
    final matches = _classHeader.allMatches(src).toList();
    for (var i = 0; i < matches.length; i++) {
      final m = matches[i];
      final end = i + 1 < matches.length ? matches[i + 1].start : src.length;
      decls.add(
        _Decl(
          e.key,
          m.group(2)!,
          m.group(1) != null,
          m.group(3)!,
          '\n'.allMatches(src.substring(0, m.start)).length + 1,
          src.substring(m.end, end),
        ),
      );
    }
  }

  final byName = {for (final d in decls) d.name: d};
  final collected = <String>{};
  var grew = true;
  while (grew) {
    grew = false;
    for (final d in decls) {
      final parent = d.parent;
      if (parent == null || collected.contains(d.name)) continue;
      if (_roots.contains(parent) || collected.contains(parent)) {
        collected.add(d.name);
        grew = true;
      }
    }
  }

  bool named(_Decl d, Set<String> seen) {
    if (d.ownsInterface) return true;
    final parent = d.parent;
    final pd = parent == null ? null : byName[parent];
    if (pd == null || !seen.add(pd.name)) return false;
    return named(pd, seen);
  }

  final out = <String>[];
  for (final d in decls) {
    if (!collected.contains(d.name) || d.isAbstract) continue;
    final getter = RegExp(
      '\\bget\\s+analyticsName\\s*(?:=>|\\{\\s*return)\\s*[\'"]${d.name}[\'"]',
    );
    if (!named(d, {d.name}) || !getter.hasMatch(d.body)) {
      out.add('${d.path}:${d.line} ${d.name}');
    }
  }
  return out..sort();
}

/// Reads `packages/*/lib` and `apps/*/lib` under [root], skipping generated files.
Map<String, String> readBlocSources(String root) {
  final out = <String, String>{};
  for (final top in ['packages', 'apps']) {
    final dir = Directory(p.join(root, top));
    if (!dir.existsSync()) continue;
    for (final f in dir.listSync(recursive: true).whereType<File>()) {
      final rel = p.relative(f.path, from: root);
      final parts = p.split(rel);
      if (parts.length < 3 || parts[2] != 'lib' || !rel.endsWith('.dart')) {
        continue;
      }
      if (RegExp(r'\.(g|freezed|gr|config|mocks)\.dart$').hasMatch(rel)) {
        continue;
      }
      out[rel] = f.readAsStringSync();
    }
  }
  return out;
}
