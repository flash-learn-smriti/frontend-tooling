import 'package:agentctl/src/plan/domain/entities/package_baseline.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/version_steps.dart';

List<String> stepVersionIssues(
  Plan plan,
  Map<String, PackageBaseline> baselines,
) {
  final List<String> issues = <String>[];
  final Map<String, String> previous = <String, String>{
    for (final MapEntry<String, PackageBaseline> e in baselines.entries)
      e.key: e.value.version,
  };
  for (final Chain chain in plan.chains) {
    issues.addAll(_chainVersionIssues(chain, previous));
  }
  return issues;
}

List<String> _chainVersionIssues(Chain chain, Map<String, String> previous) {
  final List<String> issues = <String>[];
  final Map<String, String> first = <String, String>{};
  for (final Step step in chain.steps) {
    issues.addAll(_stepVersionIssues(chain, step, first, previous));
  }
  return issues;
}

List<String> _stepVersionIssues(
  Chain chain,
  Step step,
  Map<String, String> first,
  Map<String, String> previous,
) {
  final List<String> issues = <String>[];
  final Map<String, String> versions = step.versions;
  final String prefix = '${step.path}: version: ';
  for (final String pkg in step.packages) {
    final String? v = versions[pkg];
    if (first.containsKey(pkg)) {
      if (v != null) {
        issues.add(
          "$prefix$pkg's version is set by ${first[pkg]} in chain "
          '${chain.tag}; drop it here',
        );
      }
      continue;
    }
    first[pkg] = step.id;
    if (v == null) {
      issues.add(
        "${prefix}chain ${chain.tag}'s first step on $pkg must set its "
        'version',
      );
      continue;
    }
    final String? issue = _versionIssue(pkg, v, previous[pkg]);
    if (issue != null) {
      issues.add('$prefix$issue');
    }
    previous[pkg] = v;
  }
  return issues;
}

String? _versionIssue(String pkg, String to, String? from) {
  if (from == null || from.isEmpty) {
    if (isVersion(to, build: false) || isVersion(to, build: true)) {
      return null;
    }
    return '"$to" for $pkg is not major.minor.patch';
  }
  final bool build = from.contains('+');
  if (!isVersion(to, build: build)) {
    return '"$to" for $pkg is not major.minor.patch${build ? '+build' : ''}';
  }
  if (!isNextCore(from, to)) {
    return '$pkg $to is not one step from $from (next patch, minor or major)';
  }
  if (!isNextBuild(from, to)) {
    return '$pkg $to must raise the build number of $from by one';
  }
  return null;
}
