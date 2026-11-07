import 'package:agentctl/src/plan/domain/entities/package_baseline.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/version_steps.dart';

/// Chain by chain, each package's first step sets `version:` one step above
/// the one before ([baselines] first); no later step of the chain sets it.
List<String> stepVersionIssues(
  Plan plan,
  Map<String, PackageBaseline> baselines,
) {
  final issues = <String>[];
  final previous = {for (final e in baselines.entries) e.key: e.value.version};
  for (final chain in plan.chains) {
    final first = <String, String>{};
    for (final step in chain.steps) {
      final versions = step.versions;
      final prefix = '${step.path}: version: ';
      for (final pkg in step.packages) {
        final v = versions[pkg];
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
        final issue = _versionIssue(pkg, v, previous[pkg]);
        if (issue != null) issues.add('$prefix$issue');
        previous[pkg] = v;
      }
    }
  }
  return issues;
}

String? _versionIssue(String pkg, String to, String? from) {
  if (from == null || from.isEmpty) {
    if (isVersion(to, build: false) || isVersion(to, build: true)) return null;
    return '"$to" for $pkg is not major.minor.patch';
  }
  final build = from.contains('+');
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
