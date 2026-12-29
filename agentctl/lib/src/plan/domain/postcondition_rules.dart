import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/ws_runner.dart' show HostLayout;

final RegExp _symbol = RegExp(r'^[A-Za-z_$][\w$]*$');

/// ponytail: an owner must be UpperCamelCase, so a lowercase file name such as shell.dart is never read as Owner.name.
final RegExp _ownedSymbol = RegExp(r'^_?[A-Z][\w$]*\.[A-Za-z_$][\w$]*$');

bool isSymbolEntry(String s) => isPlainSymbol(s) || _ownedSymbol.hasMatch(s);

bool isPlainSymbol(String s) => _symbol.hasMatch(s);

String? resolveStepPath(String path, List<String> packageDirs) {
  if (path.startsWith('/') || path.split('/').contains('..')) {
    return null;
  }
  if (HostLayout.inMemberRoot(path)) {
    return p.posix.normalize(path);
  }
  if (packageDirs.length == 1) {
    return p.posix.normalize('${packageDirs.single}/$path');
  }
  return null;
}

bool _isPath(String path, List<String> packageDirs) {
  final String? resolved = path.isEmpty
      ? null
      : resolveStepPath(path, packageDirs);
  return resolved != null &&
      packageDirs.any((String d) => resolved.startsWith('$d/'));
}

String _outside(String key, String entry) =>
    "$key: $entry is not a path inside the step's packages";

List<String> postconditionIssues(
  Step step,
  List<String> packageDirs,
) => <String>[
  ..._deletesIssues(step.fields['deletes'], packageDirs),
  ..._movesIssues(step.fields['moves'], step.fields['deletes'], packageDirs),
  ..._exportsIssues(step.fields['exports'], packageDirs),
];

List<String> _deletesIssues(Object? raw, List<String> packageDirs) {
  if (raw == null) {
    return const <String>[];
  }
  if (raw is! List || raw.any((Object? e) => e is! String || e.isEmpty)) {
    return const <String>['deletes: must be a list of paths and symbols'];
  }
  final List<String> out = <String>[];
  for (final String entry in raw.cast<String>()) {
    if (entry.contains('/')) {
      if (!_isPath(entry, packageDirs)) {
        out.add(_outside('deletes', entry));
      }
    } else if (!isSymbolEntry(entry)) {
      out.add('deletes: $entry is neither a path nor a symbol');
    }
  }
  return out;
}

List<String> _movesIssues(
  Object? raw,
  Object? deletes,
  List<String> packageDirs,
) {
  if (raw == null) {
    return const <String>[];
  }
  if (raw is! Map || raw.values.any((Object? v) => v is! String || v.isEmpty)) {
    return const <String>['moves: must map each from path to its to path'];
  }
  final Set<String> deleted = _resolvedDeletePaths(deletes, packageDirs);
  return <String>[
    for (final MapEntry<dynamic, dynamic> e in raw.entries)
      ..._moveEntryIssues('${e.key}', '${e.value}', deleted, packageDirs),
  ];
}

List<String> _moveEntryIssues(
  String from,
  String to,
  Set<String> deleted,
  List<String> packageDirs,
) {
  final String? resolvedFrom = resolveStepPath(from, packageDirs);
  final String? resolvedTo = resolveStepPath(to, packageDirs);
  return <String>[
    if (!_isPath(from, packageDirs)) _outside('moves', from),
    if (!_isPath(to, packageDirs)) _outside('moves', to),
    if (from == to || (resolvedFrom != null && resolvedFrom == resolvedTo))
      'moves: $from moves onto itself',
    if (resolvedTo != null && deleted.contains(resolvedTo))
      'moves: $to is also in deletes:',
  ];
}

Set<String> _resolvedDeletePaths(Object? deletes, List<String> packageDirs) {
  if (deletes is! List) {
    return const <String>{};
  }
  return <String>{
    for (final Object? entry in deletes)
      if (entry is String && entry.contains('/'))
        ?resolveStepPath(entry, packageDirs),
  };
}

List<String> _exportsIssues(Object? raw, List<String> packageDirs) {
  if (raw == null) {
    return const <String>[];
  }
  if (raw is! Map || raw.values.any(_isBadExportValue)) {
    return const <String>['exports: must map each barrel to a list of symbols'];
  }
  return <String>[
    for (final MapEntry<dynamic, dynamic> e in raw.entries)
      ..._barrelIssues(
        '${e.key}',
        (e.value as List<dynamic>).cast<String>(),
        packageDirs,
      ),
  ];
}

bool _isBadExportValue(Object? v) =>
    v is! List || v.isEmpty || v.any((Object? s) => s is! String || s.isEmpty);

List<String> _barrelIssues(
  String barrel,
  List<String> symbols,
  List<String> packageDirs,
) {
  final Set<String> required = symbols
      .where((String s) => !s.startsWith('-'))
      .toSet();
  final Set<String> forbidden = symbols
      .where((String s) => s.startsWith('-'))
      .map((String s) => s.substring(1))
      .toSet();
  return <String>[
    if (!barrel.endsWith('.dart') || !_isPath(barrel, packageDirs))
      "exports: $barrel is not a barrel inside the step's packages",
    for (final String symbol in symbols)
      if (!isPlainSymbol(_symbolName(symbol)))
        'exports: $symbol is not a symbol',
    for (final String name in required.intersection(forbidden))
      'exports: $barrel both requires and forbids $name',
  ];
}

String _symbolName(String symbol) =>
    symbol.startsWith('-') ? symbol.substring(1) : symbol;
