import 'package:agentctl/src/core/dart_source.dart';
import 'package:agentctl/src/gates/domain/declarations.dart';
import 'package:agentctl/src/gates/domain/refactor_cases.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/plan/domain/postcondition_rules.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:path/path.dart' as p;

abstract class SourceView {
  bool exists(String path);

  String read(String path);

  List<String> dartFiles(String dir);
}

const List<String> _searchRoots = <String>['packages', 'apps', 'tool'];

final RegExp _directive = RegExp(
  r'''^[ \t]*(import|export|part)\s+['"]([^'"]+)['"]([^;]*);''',
  multiLine: true,
);

final RegExp _conditionalClause = RegExp(
  r'''\bif\s*\([^)]*\)\s*['"][^'"]*['"]''',
);

final RegExp _combinator = RegExp(
  r'\b(show|hide)\s+([\s\S]*?)(?=\s+(?:show|hide)\b|$)',
);

String? _resolveImport(SourceView view, String importer, String uri) {
  if (uri.startsWith('package:')) {
    final int slash = uri.indexOf('/');
    if (slash < 0) {
      return null;
    }
    final String pkg = uri.substring('package:'.length, slash);
    final String rel = uri.substring(slash + 1);
    for (final String root in _searchRoots) {
      final String candidate = '$root/$pkg/lib/$rel';
      if (view.exists(candidate)) {
        return candidate;
      }
    }
    return null;
  }
  return p.posix.normalize(p.posix.join(p.posix.dirname(importer), uri));
}

bool _importTargets(String importer, String uri, String target) {
  if (uri.startsWith('package:')) {
    final int slash = uri.indexOf('/');
    if (slash < 0) {
      return false;
    }
    final String pkg = uri.substring('package:'.length, slash);
    final String rel = uri.substring(slash + 1);
    return _searchRoots.any((String root) => target == '$root/$pkg/lib/$rel');
  }
  return p.posix.normalize(p.posix.join(p.posix.dirname(importer), uri)) ==
      target;
}

Set<String> _names(String? list) => <String>{
  for (final String s in (list ?? '').split(','))
    if (s.trim().isNotEmpty) s.trim(),
};

List<String> _libraryUnit(SourceView view, String lib) => <String>[
  lib,
  for (final RegExpMatch m in _directive.allMatches(
    stripComments(view.read(lib)),
  ))
    if (m[1] == 'part') ?_partPath(view, lib, m[2]!),
];

String? _partPath(SourceView view, String lib, String uri) {
  final String? part = _resolveImport(view, lib, uri);
  return part != null && view.exists(part) ? part : null;
}

bool _providesSymbol(
  SourceView view,
  String lib,
  String name,
  Set<String> seen,
) {
  if (!seen.add(lib) || !view.exists(lib)) {
    return false;
  }
  for (final String unit in _libraryUnit(view, lib)) {
    if (declaresTopLevel(view.read(unit), name)) {
      return true;
    }
  }
  for (final RegExpMatch m in _directive.allMatches(
    stripComments(view.read(lib)),
  )) {
    if (m[1] != 'export') {
      continue;
    }
    final Set<String> show = <String>{};
    final Set<String> hide = <String>{};
    final String tail = m[3]!.replaceAll(_conditionalClause, '');
    for (final RegExpMatch c in _combinator.allMatches(tail)) {
      (c[1] == 'show' ? show : hide).addAll(_names(c[2]));
    }
    final bool filtered = show.isNotEmpty
        ? !show.contains(name)
        : hide.contains(name);
    if (filtered) {
      continue;
    }
    final String? target = _resolveImport(view, lib, m[2]!);
    if (target != null && _providesSymbol(view, target, name, seen)) {
      return true;
    }
  }
  return false;
}

List<String> postconditionProblems(
  Step step,
  List<String> packageDirs,
  SourceView view,
) {
  final List<String> out = <String>[];
  for (final String entry in step.deletes) {
    if (entry.contains('/')) {
      final String? path = resolveStepPath(entry, packageDirs);
      if (path != null && view.exists(path)) {
        out.add('deletes: $entry still exists');
      }
      continue;
    }
    final int dot = entry.indexOf('.');
    final DeclKey key = dot < 0
        ? (null, entry)
        : (entry.substring(0, dot), entry.substring(dot + 1));
    for (final String dir in packageDirs) {
      final String? hit = view
          .dartFiles(dir)
          .where((String f) => declaresKey(view.read(f), key))
          .firstOrNull;
      if (hit != null) {
        out.add('deletes: $entry still declared in $hit');
        break;
      }
    }
  }
  for (final MapEntry<String, String>(key: String fromRaw, value: String toRaw)
      in step.moves.entries) {
    final String? from = resolveStepPath(fromRaw, packageDirs);
    final String? to = resolveStepPath(toRaw, packageDirs);
    if (from == null || to == null) {
      continue;
    }
    if (view.exists(from)) {
      out.add('moves: $fromRaw still exists');
    }
    if (!view.exists(to)) {
      out.add('moves: $toRaw is missing');
    }
    final String? importer =
        <String>[
          for (final String root in _searchRoots) ...view.dartFiles(root),
        ].where((String f) => f != from).where((String f) {
          return _directive
              .allMatches(stripComments(view.read(f)))
              .any((RegExpMatch m) => _importTargets(f, m[2]!, from));
        }).firstOrNull;
    if (importer != null) {
      out.add('moves: $importer still imports $fromRaw');
    }
  }
  for (final MapEntry<String, List<String>>(
        key: String barrelRaw,
        value: List<String> symbols,
      )
      in step.exports.entries) {
    final String? barrel = resolveStepPath(barrelRaw, packageDirs);
    if (barrel == null) {
      continue;
    }
    for (final String symbol in symbols) {
      final bool negated = symbol.startsWith('-');
      final String name = negated ? symbol.substring(1) : symbol;
      final bool exported = _providesSymbol(view, barrel, name, <String>{});
      if (negated && exported) {
        out.add('exports: $barrelRaw still exports $name');
      } else if (!negated && !exported) {
        out.add('exports: $barrelRaw does not export $name');
      }
    }
  }
  return out;
}

String _label(DeclKey key) => key.$1 == null ? key.$2 : '${key.$1}.${key.$2}';

List<String> stubDriftFindings(
  Iterable<DeclKey> stubs,
  Map<DeclKey, String> red,
  Map<DeclKey, String> green,
) => <String>[
  for (final DeclKey key in stubs.toSet())
    if (red[key] != null && green[key] != red[key])
      '${_label(key)}: declared as "${red[key]}", now "${green[key] ?? 'missing'}"',
];

List<String> outsideTestFiles({
  required List<Change> changes,
  required List<String> packageDirs,
  required Iterable<String> allowed,
  required Iterable<String> moved,
}) {
  final Set<String> ok = <String>{...allowed, ...moved};
  return <String>[
    for (final Change c in changes)
      if (c.isTest &&
          c.isDart &&
          !isGenerated(c.path) &&
          c.path.endsWith('_test.dart') &&
          packageDirs.any((String d) => c.path.startsWith('$d/')) &&
          !c.path.contains('/test/support/') &&
          !ok.contains(c.path))
        c.path,
  ];
}

Set<String> _casesIn(String? source) => source == null
    ? <String>{}
    : caseNames(<String, String>{'': source}).keys.toSet();

/// ponytail: moves: names whole files, so moving only some cases of a file that stays is reported.
List<String> movedCaseProblems({
  required Map<String, String> before,
  required Map<String, String> after,
  required Map<String, String> moves,
  required Set<String> removed,
}) {
  final List<String> out = <String>[];
  for (final String from in before.keys) {
    final Set<String> lost = _casesIn(before[from])
        .difference(_casesIn(after[from]))
        .difference(removed);
    for (final String to in after.keys) {
      if (to == from || moves[from] == to) {
        continue;
      }
      final Set<String> gained = _casesIn(after[to])
          .difference(_casesIn(before[to]));
      for (final String name in lost.where(gained.contains)) {
        out.add('$to (case "$name" moved from $from without moves:)');
      }
    }
  }
  return out;
}

bool onlyRemovesCases(String? before, String? after, Set<String> removed) {
  if (before == null || after == null) {
    return false;
  }
  final Set<String> was = _casesIn(before);
  final Set<String> now = _casesIn(after);
  final Set<String> lost = was.difference(now);
  return now.difference(was).isEmpty &&
      lost.isNotEmpty &&
      lost.every(removed.contains);
}
