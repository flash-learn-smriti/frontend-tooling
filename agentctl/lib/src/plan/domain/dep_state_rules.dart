import 'package:agentctl/src/plan/domain/entities/dep_entry.dart';
import 'package:agentctl/src/plan/domain/entities/package_baseline.dart';
import 'package:agentctl/src/plan/domain/spec.dart';

/// In plan order from [baselines]: no add of a package already depended
/// on, no remove of one that isn't, and a characterize step in a Flutter
/// package without `fuzz_support` adds `dev:fuzz_support`.
List<String> depStateIssues(Plan plan, Map<String, PackageBaseline> baselines) {
  final issues = <String>[];
  final state = <String, Set<String>>{};
  for (final chain in plan.chains) {
    for (final step in chain.steps) {
      for (final pkg in step.packages) {
        final names = state.putIfAbsent(pkg, () {
          final b = baselines[pkg];
          return b == null ? <String>{} : {...b.deps, ...b.devDeps};
        });
        final deps = step.deps[pkg];
        for (final raw in deps?.remove ?? const <String>[]) {
          final name = DepEntry.parse(raw)?.name;
          if (name == null) continue;
          if (!names.remove(name)) {
            issues.add('${step.path}: deps: $pkg does not depend on $name');
          }
        }
        for (final raw in deps?.add ?? const <String>[]) {
          final name = DepEntry.parse(raw)?.name;
          if (name == null) continue;
          if (!names.add(name)) {
            issues.add(
              '${step.path}: deps: $pkg already depends on $name; '
              'changing a constraint is out of scope',
            );
          }
        }
        if (step.tdd == 'characterize' &&
            (baselines[pkg]?.flutter ?? false) &&
            pkg != 'fuzz_support' &&
            !names.contains('fuzz_support')) {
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
