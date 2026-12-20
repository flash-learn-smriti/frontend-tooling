import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/plan/domain/entities/package_baseline.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';

Future<Map<String, PackageBaseline>> packageBaselines(
  Workspace ws,
  Plan plan, {
  required GitRepositoryInterface git,
}) async {
  final Either<Failure, String> mb = await git.mergeBase(
    'HEAD',
    'origin/${HostProfile.current.baseBranch}',
  );
  final String base = mb.fold(
    (_) => 'HEAD',
    (String v) => v.isEmpty ? 'HEAD' : v,
  );
  final Set<String> names = <String>{
    for (final Chain chain in plan.chains)
      for (final Step step in chain.steps) ...step.packages,
  };
  final Map<String, PackageBaseline> out = <String, PackageBaseline>{};
  for (final String name in names) {
    final String? dir = ws.packageDir(name);
    if (dir == null) {
      continue;
    }
    final String? text = (await git.showFile(
      base,
      '$dir/pubspec.yaml',
    )).toNullable();
    if (text == null) {
      continue;
    }
    PackageBaseline.fromPubspec(text)
        .fold((_) {}, (PackageBaseline b) => out[name] = b);
  }
  return out;
}
