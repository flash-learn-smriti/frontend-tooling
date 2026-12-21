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

List<String> depsShapeIssues(
  Step step, {
  required Set<String> workspacePackages,
}) {
  final Object? version = step.fields['version'];
  final Object? deps = step.fields['deps'];
  final List<String> issues = <String>[];
  if (step.packages.length > 1) {
    final Set<String> packages = step.packages.toSet();
    bool misshapen = version != null && version is! Map;
    if (version is Map) {
      misshapen |= version.keys.any((Object? k) => !packages.contains('$k'));
    }
    if (deps != null) {
      if (deps is! Map) {
        misshapen = true;
      } else {
        for (final MapEntry<dynamic, dynamic> e in deps.entries) {
          if (!packages.contains('${e.key}')) {
            misshapen = true;
          } else {
            issues.addAll(_packageIssues(e.value, workspacePackages));
          }
        }
      }
    }
    if (misshapen) {
      issues.insert(0, _multiMessage);
    }
    return issues;
  }
  if (deps != null) {
    issues.addAll(_packageIssues(deps, workspacePackages));
  }
  return issues;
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
    final String key = '${e.key}';
    final dynamic value = e.value;
    if ((key != 'add' && key != 'remove' && key != 'upgrade') ||
        value is! List ||
        value.any((Object? v) => v is! String)) {
      issues.add(
        'deps: only add:, remove: and upgrade: lists of strings (found $key)',
      );
    } else if (key == 'upgrade') {
      for (final String raw in value.cast<String>()) {
        final String? issue = _upgradeIssue(raw, workspacePackages);
        if (issue != null) {
          issues.add(issue);
        }
      }
    } else if (key == 'add') {
      for (final String raw in value.cast<String>()) {
        final String? issue = _addIssue(raw, workspacePackages);
        if (issue != null) {
          issues.add(issue);
        }
      }
    } else {
      for (final String raw in value.cast<String>()) {
        if (!RegExp(r'^[a-z_][a-z0-9_]*$').hasMatch(raw)) {
          issues.add('deps: remove: takes bare package names ("$raw")');
        }
      }
    }
  }
  final List<String> upgrade = _listOf(deps['upgrade']);
  for (final String raw in upgrade) {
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
