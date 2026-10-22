import 'package:agentctl/src/plan/domain/entities/dep_entry.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';

/// Packages `pub add` cannot name without an `{sdk:}` source.
const flutterSdkPackages = {
  'flutter',
  'flutter_test',
  'flutter_localizations',
  'flutter_driver',
  'flutter_web_plugins',
  'integration_test',
};

/// What is wrong with the shape of [step]'s `version:` and `deps:`;
/// [workspacePackages] are the root pubspec's members by directory name.
List<String> depsShapeIssues(
  Step step, {
  required Set<String> workspacePackages,
}) {
  final version = step.fields['version'];
  final deps = step.fields['deps'];
  final issues = <String>[];
  if (step.packages.length > 1) {
    final packages = step.packages.toSet();
    var misshapen = version != null && version is! Map;
    if (version is Map) {
      misshapen |= version.keys.any((k) => !packages.contains('$k'));
    }
    if (deps != null) {
      if (deps is! Map) {
        misshapen = true;
      } else {
        for (final e in deps.entries) {
          if (!packages.contains('${e.key}')) {
            misshapen = true;
          } else {
            issues.addAll(_packageIssues(e.value, workspacePackages));
          }
        }
      }
    }
    if (misshapen) issues.insert(0, _multiMessage);
    return issues;
  }
  if (deps != null) issues.addAll(_packageIssues(deps, workspacePackages));
  return issues;
}

const _multiMessage =
    'version: and deps: of a step with several packages are maps keyed by '
    'its packages';

List<String> _packageIssues(Object? deps, Set<String> workspacePackages) {
  if (deps is! Map) {
    return const ['deps: only add: and remove: lists of strings (found deps)'];
  }
  final issues = <String>[];
  for (final e in deps.entries) {
    final key = '${e.key}';
    final value = e.value;
    if ((key != 'add' && key != 'remove') ||
        value is! List ||
        value.any((v) => v is! String)) {
      issues.add('deps: only add: and remove: lists of strings (found $key)');
    } else if (key == 'add') {
      for (final raw in value.cast<String>()) {
        final issue = _addIssue(raw, workspacePackages);
        if (issue != null) issues.add(issue);
      }
    } else {
      for (final raw in value.cast<String>()) {
        if (!RegExp(r'^[a-z_][a-z0-9_]*$').hasMatch(raw)) {
          issues.add('deps: remove: takes bare package names ("$raw")');
        }
      }
    }
  }
  return issues;
}

String? _addIssue(String raw, Set<String> workspacePackages) {
  final entry = DepEntry.parse(raw);
  if (entry == null) {
    return 'deps: "$raw" is not [dev:]name[:constraint] with a pub.dev '
        'version constraint';
  }
  final name = entry.name;
  if (flutterSdkPackages.contains(name)) {
    return 'deps: $name is a Flutter SDK package';
  }
  final bare = entry.constraint == null || entry.constraint == 'any';
  if (workspacePackages.contains(name)) {
    return entry.constraint == null
        ? null
        : 'deps: $name is a workspace package; name it bare';
  }
  return bare ? 'deps: $name needs a version constraint' : null;
}
