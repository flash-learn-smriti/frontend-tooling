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
      for (final String pkg in step.packages) {
        final Map<String, String?> names = state.putIfAbsent(pkg, () {
          final PackageBaseline? b = baselines[pkg];
          if (b == null) {
            return <String, String?>{};
          }
          return <String, String?>{
            for (final String n in <String>{...b.deps, ...b.devDeps})
              n: b.constraints[n],
          };
        });
        final PackageDeps? deps = step.deps[pkg];
        for (final String raw in deps?.remove ?? const <String>[]) {
          final String? name = DepEntry.parse(raw)?.name;
          if (name == null) {
            continue;
          }
          if (!names.containsKey(name)) {
            issues.add('${step.path}: deps: $pkg does not depend on $name');
          }
          names.remove(name);
        }
        for (final String raw in deps?.upgrade ?? const <String>[]) {
          final DepEntry? entry = DepEntry.parse(raw);
          final String? next = entry?.constraint;
          if (entry == null || next == null) {
            continue;
          }
          final String name = entry.name;
          if (!names.containsKey(name)) {
            issues.add('${step.path}: deps: $pkg does not depend on $name');
            continue;
          }
          final String? current = names[name];
          if (current == null) {
            issues.add(
              '${step.path}: deps: upgrade: $pkg does not depend on $name '
              'from pub.dev',
            );
          } else if (sameConstraint(next, current)) {
            issues.add(
              '${step.path}: deps: upgrade: $name is already $current in $pkg',
            );
          } else {
            names[name] = next;
          }
        }
        for (final String raw in deps?.add ?? const <String>[]) {
          final DepEntry? entry = DepEntry.parse(raw);
          if (entry == null) {
            continue;
          }
          if (names.containsKey(entry.name)) {
            issues.add(
              '${step.path}: deps: $pkg already depends on ${entry.name}; '
              'change its constraint with upgrade:',
            );
          } else {
            names[entry.name] = entry.constraint;
          }
        }
        if (step.tdd == 'characterize' &&
            (baselines[pkg]?.flutter ?? false) &&
            pkg != 'fuzz_support' &&
            !names.containsKey('fuzz_support')) {
          issues.add(
            '${step.path}: deps: a characterize step in $pkg needs add: '
            '[dev:fuzz_support]',
          );
        }
      }
    }
  }
  return issues;
}
