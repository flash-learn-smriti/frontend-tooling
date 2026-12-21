library;

import 'package:agentctl/src/core/dart_source.dart';
import 'package:path/path.dart' as p;

final RegExp _directive = RegExp(
  r'''^\s*(import|export)\s+['"]([^'"]+)['"]''',
  multiLine: true,
);

Map<String, int> caseNames(Map<String, String> testSources) {
  final Map<String, int> names = <String, int>{};
  for (final String src in testSources.values) {
    for (final String declaration in testDeclarations(src)) {
      if (declaration.startsWith('group: ')) {
        continue;
      }
      final String name = declaration.substring(declaration.indexOf(': ') + 2);
      names[name] = (names[name] ?? 0) + 1;
    }
  }
  return names;
}

int assertionTotal(Map<String, String> testSources) => testSources.values.fold(
  0,
  (int sum, String src) => sum + assertionCount(src),
);

List<String> lostCases(Map<String, int> before, Map<String, int> after) =>
    <String>[
      for (final MapEntry<String, int> e in before.entries)
        if ((after[e.key] ?? 0) < e.value) e.key,
    ]..sort();

/// ponytail: `import`s inside lib and `part` files are not followed.
List<String> testsToRun({
  required Map<String, String> testSources,
  required Map<String, String> libSources,
  required Set<String> changedLib,
  required Set<String> changedTests,
  required String packageName,
}) {
  final Map<String, Set<String>> exportedBy = <String, Set<String>>{};
  libSources.forEach((String path, String src) {
    for (final String target in _targets(path, src, packageName, 'export')) {
      (exportedBy[target] ??= <String>{}).add(path);
    }
  });

  final Set<String> reach = <String>{...changedLib};
  final List<String> pending = <String>[...changedLib];
  while (pending.isNotEmpty) {
    for (final String exporter
        in exportedBy[pending.removeLast()] ?? <String>{}) {
      if (reach.add(exporter)) {
        pending.add(exporter);
      }
    }
  }
  reach.addAll(changedTests.where((String t) => !t.endsWith('_test.dart')));

  return <String>[
    for (final MapEntry<String, String> e in testSources.entries)
      if (e.key.endsWith('_test.dart') &&
          (changedTests.contains(e.key) ||
              _targets(e.key, e.value, packageName, null).any(reach.contains)))
        e.key,
  ]..sort();
}

Iterable<String> _targets(
  String from,
  String src,
  String packageName,
  String? kind,
) sync* {
  for (final RegExpMatch m in _directive.allMatches(stripComments(src))) {
    if (kind != null && m[1] != kind) {
      continue;
    }
    final String uri = m[2]!;
    if (uri.startsWith('dart:')) {
      continue;
    }
    if (uri.startsWith('package:')) {
      final String prefix = 'package:$packageName/';
      if (uri.startsWith(prefix)) {
        yield 'lib/${uri.substring(prefix.length)}';
      }
    } else if (!uri.contains(':')) {
      yield p.posix.normalize(p.posix.join(p.posix.dirname(from), uri));
    }
  }
}
