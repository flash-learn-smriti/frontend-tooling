import 'package:agentctl/src/plan/domain/entities/dep_entry.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';

const Set<String> flutterSdkPackages = <String>{
  'flutter',
  'flutter_test',
  'flutter_localizations',
  'flutter_driver',
  'flutter_web_plugins',
  'integration_test',
};

const Set<String> _depsKeys = <String>{'add', 'remove', 'upgrade'};

final RegExp _bareName = RegExp(r'^[a-z_][a-z0-9_]*$');

List<String> depsShapeIssues(
  Step step, {
  required Set<String> workspacePackages,
}) {
  final Object? version = step.fields['version'];
  final Object? deps = step.fields['deps'];
  if (step.packages.length > 1) {
    return _multiPackageIssues(
      step.packages.toSet(),
      version: version,
      deps: deps,
      workspacePackages: workspacePackages,
    );
  }
  if (deps == null) {
    return <String>[];
  }
  return _packageIssues(deps, workspacePackages);
}

List<String> _multiPackageIssues(
  Set<String> packages, {
  required Object? version,
  required Object? deps,
  required Set<String> workspacePackages,
}) {
  final List<String> issues = <String>[];
  final bool depsMisshapen =
      deps != null &&
      _collectDepsIssues(deps, packages, workspacePackages, issues);
  if (_versionMisshapen(version, packages) || depsMisshapen) {
    issues.insert(0, _multiMessage);
  }
  return issues;
}

bool _versionMisshapen(Object? version, Set<String> packages) {
  if (version is Map) {
    return version.keys.any((Object? k) => !packages.contains('$k'));
  }
  return version != null;
}

bool _collectDepsIssues(
  Object? deps,
  Set<String> packages,
  Set<String> workspacePackages,
  List<String> issues,
) {
  if (deps is! Map) {
    return true;
  }
  bool misshapen = false;
  for (final MapEntry<dynamic, dynamic> e in deps.entries) {
    if (packages.contains('${e.key}')) {
      issues.addAll(_packageIssues(e.value, workspacePackages));
    } else {
      misshapen = true;
    }
  }
  return misshapen;
}

const String _multiMessage =
    'version: and deps: of a step with several packages are maps keyed by '
    'its packages';

List<String> _packageIssues(Object? deps, Set<String> workspacePackages) {
  if (deps is! Map) {
    return const <String>[
      'deps: only add:, remove: and upgrade: lists of strings (found deps)',
    ];
  }
  final List<String> issues = <String>[];
  for (final MapEntry<dynamic, dynamic> e in deps.entries) {
    issues.addAll(_entryIssues('${e.key}', e.value, workspacePackages));
  }
  issues.addAll(_crossKeyIssues(deps));
  return issues;
}

List<String> _entryIssues(String key, Object? value, Set<String> ws) {
  if (!_isWellFormed(key, value)) {
    return <String>[
      'deps: only add:, remove: and upgrade: lists of strings (found $key)',
    ];
  }
  final List<String> raws = (value! as List<Object?>).cast<String>();
  return switch (key) {
    'upgrade' => _issuesOf(raws, (String raw) => _upgradeIssue(raw, ws)),
    'add' => _issuesOf(raws, (String raw) => _addIssue(raw, ws)),
    _ => _removeIssues(raws),
  };
}

bool _isWellFormed(String key, Object? value) =>
    _depsKeys.contains(key) &&
    value is List &&
    value.every((Object? v) => v is String);

List<String> _issuesOf(
  Iterable<String> raws,
  String? Function(String raw) check,
) => <String>[for (final String raw in raws) ?check(raw)];

List<String> _removeIssues(Iterable<String> raws) => <String>[
  for (final String raw in raws)
    if (!_bareName.hasMatch(raw))
      'deps: remove: takes bare package names ("$raw")',
];

List<String> _crossKeyIssues(Map<Object?, Object?> deps) {
  final List<String> issues = <String>[];
  for (final String raw in _listOf(deps['upgrade'])) {
    final String? name = DepEntry.parse(raw)?.name;
    if (name == null) {
      continue;
    }
    if (_listOf(deps['add'])
        .any((String a) => DepEntry.parse(a)?.name == name)) {
      issues.add('deps: $name is in both upgrade: and add:');
    }
    if (_listOf(deps['remove']).contains(name)) {
      issues.add('deps: $name is in both upgrade: and remove:');
    }
  }
  return issues;
}

List<String> _listOf(Object? value) =>
    value is List ? value.whereType<String>().toList() : const <String>[];

String? _upgradeIssue(String raw, Set<String> workspacePackages) {
  if (raw.startsWith('dev:')) {
    return 'deps: upgrade: takes no dev: prefix ("$raw")';
  }
  final DepEntry? entry = DepEntry.parse(raw);
  if (entry == null) {
    return 'deps: upgrade: "$raw" is not name:constraint with a pub.dev '
        'version constraint';
  }
  final String name = entry.name;
  if (flutterSdkPackages.contains(name)) {
    return 'deps: $name is a Flutter SDK package';
  }
  if (workspacePackages.contains(name)) {
    return 'deps: upgrade: $name is a workspace package';
  }
  if (entry.constraint == null || entry.constraint == 'any') {
    return 'deps: upgrade: $name needs a version constraint';
  }
  return null;
}

String? _addIssue(String raw, Set<String> workspacePackages) {
  final DepEntry? entry = DepEntry.parse(raw);
  if (entry == null) {
    return 'deps: "$raw" is not [dev:]name[:constraint] with a pub.dev '
        'version constraint';
  }
  final String name = entry.name;
  if (flutterSdkPackages.contains(name)) {
    return 'deps: $name is a Flutter SDK package';
  }
  final bool bare = entry.constraint == null || entry.constraint == 'any';
  if (workspacePackages.contains(name)) {
    return entry.constraint == null
        ? null
        : 'deps: $name is a workspace package; name it bare';
  }
  return bare ? 'deps: $name needs a version constraint' : null;
}
