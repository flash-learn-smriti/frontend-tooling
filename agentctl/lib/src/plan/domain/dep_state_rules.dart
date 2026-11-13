import 'package:agentctl/src/plan/domain/entities/dep_entry.dart';
import 'package:agentctl/src/plan/domain/entities/package_baseline.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/version_constraints.dart';

/// In plan order from [baselines], tracking each package's dependencies as
/// name → pub.dev constraint (null when it has none): within a step,
/// removes, then upgrades, then adds. No add of a package already depended
/// on, no remove or upgrade of one that isn't, no upgrade of a dependency
/// without a pub.dev constraint or to the constraint it already has, and a
/// characterize step in a Flutter package without `fuzz_support` adds
/// `dev:fuzz_support`.
List<String> depStateIssues(Plan plan, Map<String, PackageBaseline> baselines) {
  final issues = <String>[];
  final state = <String, Map<String, String?>>{};
  for (final chain in plan.chains) {
    for (final step in chain.steps) {
      for (final pkg in step.packages) {
        final names = state.putIfAbsent(pkg, () {
          final b = baselines[pkg];
          if (b == null) return <String, String?>{};
          return {
            for (final n in {...b.deps, ...b.devDeps}) n: b.constraints[n],
          };
        });
        final deps = step.deps[pkg];
        for (final raw in deps?.remove ?? const <String>[]) {
          final name = DepEntry.parse(raw)?.name;
          if (name == null) continue;
          if (!names.containsKey(name)) {
            issues.add('${step.path}: deps: $pkg does not depend on $name');
          }
          names.remove(name);
        }
        for (final raw in deps?.upgrade ?? const <String>[]) {
          final entry = DepEntry.parse(raw);
          final next = entry?.constraint;
          if (entry == null || next == null) continue;
          final name = entry.name;
          if (!names.containsKey(name)) {
            issues.add('${step.path}: deps: $pkg does not depend on $name');
            continue;
          }
          final current = names[name];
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
        for (final raw in deps?.add ?? const <String>[]) {
          final entry = DepEntry.parse(raw);
          if (entry == null) continue;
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
