import 'package:agentctl/src/plan/domain/entities/dep_entry.dart';
import 'package:agentctl/src/plan/domain/entities/package_baseline.dart';
import 'package:agentctl/src/plan/domain/entities/package_deps.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/version_constraints.dart';

List<String> depStateIssues(Plan plan, Map<String, PackageBaseline> baselines) {
  final List<String> issues = <String>[];
  final Map<String, Map<String, String?>> state =
      <String, Map<String, String?>>{};
  for (final Chain chain in plan.chains) {
    for (final Step step in chain.steps) {
      _applyStep(step, baselines, state, issues);
    }
  }
  return issues;
}

void _applyStep(
  Step step,
  Map<String, PackageBaseline> baselines,
  Map<String, Map<String, String?>> state,
  List<String> issues,
) {
  for (final String pkg in step.packages) {
    final Map<String, String?> names = state.putIfAbsent(
      pkg,
      () => _initialNames(baselines[pkg]),
    );
    final PackageDeps? deps = step.deps[pkg];
    for (final String raw in deps?.remove ?? const <String>[]) {
      _applyRemove(step.path, pkg, raw, names, issues);
    }
    for (final String raw in deps?.upgrade ?? const <String>[]) {
      _applyUpgrade(step.path, pkg, raw, names, issues);
    }
    for (final String raw in deps?.add ?? const <String>[]) {
      _applyAdd(step.path, pkg, raw, names, issues);
    }
    if (_needsFuzzSupport(step, pkg, baselines[pkg], names)) {
      issues.add(
        '${step.path}: deps: a characterize step in $pkg needs add: '
        '[dev:fuzz_support]',
      );
    }
  }
}

Map<String, String?> _initialNames(PackageBaseline? baseline) {
  if (baseline == null) {
    return <String, String?>{};
  }
  return <String, String?>{
    for (final String n in <String>{...baseline.deps, ...baseline.devDeps})
      n: baseline.constraints[n],
  };
}

void _applyRemove(
  String stepPath,
  String pkg,
  String raw,
  Map<String, String?> names,
  List<String> issues,
) {
  final String? name = DepEntry.parse(raw)?.name;
  if (name == null) {
    return;
  }
  if (!names.containsKey(name)) {
    issues.add('$stepPath: deps: $pkg does not depend on $name');
  }
  names.remove(name);
}

void _applyUpgrade(
  String stepPath,
  String pkg,
  String raw,
  Map<String, String?> names,
  List<String> issues,
) {
  final DepEntry? entry = DepEntry.parse(raw);
  final String? next = entry?.constraint;
  if (entry == null || next == null) {
    return;
  }
  final String name = entry.name;
  if (!names.containsKey(name)) {
    issues.add('$stepPath: deps: $pkg does not depend on $name');
    return;
  }
  final String? current = names[name];
  if (current == null) {
    issues.add(
      '$stepPath: deps: upgrade: $pkg does not depend on $name '
      'from pub.dev',
    );
  } else if (sameConstraint(next, current)) {
    issues.add('$stepPath: deps: upgrade: $name is already $current in $pkg');
  } else {
    names[name] = next;
  }
}

void _applyAdd(
  String stepPath,
  String pkg,
  String raw,
  Map<String, String?> names,
  List<String> issues,
) {
  final DepEntry? entry = DepEntry.parse(raw);
  if (entry == null) {
    return;
  }
  if (names.containsKey(entry.name)) {
    issues.add(
      '$stepPath: deps: $pkg already depends on ${entry.name}; '
      'change its constraint with upgrade:',
    );
  } else {
    names[entry.name] = entry.constraint;
  }
}

bool _needsFuzzSupport(
  Step step,
  String pkg,
  PackageBaseline? baseline,
  Map<String, String?> names,
) {
  final bool characterizesFlutter =
      step.tdd == 'characterize' && (baseline?.flutter ?? false);
  return characterizesFlutter &&
      pkg != 'fuzz_support' &&
      !names.containsKey('fuzz_support');
}
