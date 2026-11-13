/// What `tdd: refactor` must preserve (test case names, assertions) and which
/// test files to run for a change. Pure: callers pass sources keyed by
/// package-relative posix paths.
library;

import 'package:path/path.dart' as p;

import '../../core/dart_source.dart';

final _directive = RegExp(
  r'''^\s*(import|export)\s+['"]([^'"]+)['"]''',
  multiLine: true,
);

/// Declaration names (not `group`s) over the test files, with how often each
/// occurs. File and group are ignored, so moving a case keeps it.
Map<String, int> caseNames(Map<String, String> testSources) {
  final names = <String, int>{};
  for (final src in testSources.values) {
    for (final declaration in testDeclarations(src)) {
      if (declaration.startsWith('group: ')) continue;
      final name = declaration.substring(declaration.indexOf(': ') + 2);
      names[name] = (names[name] ?? 0) + 1;
    }
  }
  return names;
}

/// Assertions summed over the test files.
int assertionTotal(Map<String, String> testSources) =>
    testSources.values.fold(0, (sum, src) => sum + assertionCount(src));

/// Names whose count dropped from [before] to [after], sorted.
List<String> lostCases(Map<String, int> before, Map<String, int> after) => [
  for (final e in before.entries)
    if ((after[e.key] ?? 0) < e.value) e.key,
]..sort();

/// The test files to run: modified ones that exist, plus those importing a
/// changed or deleted file, directly or through `export`s inside lib.
/// ponytail: `import`s inside lib and `part` files are not followed.
List<String> testsToRun({
  required Map<String, String> testSources,
  required Map<String, String> libSources,
  required Set<String> changedLib,
  required Set<String> changedTests,
  required String packageName,
}) {
  final exportedBy = <String, Set<String>>{};
  libSources.forEach((path, src) {
    for (final target in _targets(path, src, packageName, 'export')) {
      (exportedBy[target] ??= {}).add(path);
    }
  });

  final reach = <String>{...changedLib};
  final pending = [...changedLib];
  while (pending.isNotEmpty) {
    for (final exporter in exportedBy[pending.removeLast()] ?? <String>{}) {
      if (reach.add(exporter)) pending.add(exporter);
    }
  }
  reach.addAll(changedTests.where((t) => !t.endsWith('_test.dart')));

  return [
    for (final e in testSources.entries)
      if (e.key.endsWith('_test.dart') &&
          (changedTests.contains(e.key) ||
              _targets(e.key, e.value, packageName, null).any(reach.contains)))
        e.key,
  ]..sort();
}

/// Package-relative paths the [kind] directives (any when null) of [src] at
/// [from] point to; other packages and `dart:` are left out.
Iterable<String> _targets(
  String from,
  String src,
  String packageName,
  String? kind,
) sync* {
  for (final m in _directive.allMatches(stripComments(src))) {
    if (kind != null && m[1] != kind) continue;
    final uri = m[2]!;
    if (uri.startsWith('dart:')) continue;
    if (uri.startsWith('package:')) {
      final prefix = 'package:$packageName/';
      if (uri.startsWith(prefix)) {
        yield 'lib/${uri.substring(prefix.length)}';
      }
    } else if (!uri.contains(':')) {
      yield p.posix.normalize(p.posix.join(p.posix.dirname(from), uri));
    }
  }
}
