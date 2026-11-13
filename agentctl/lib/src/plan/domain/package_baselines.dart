import '../../workspace/domain/repositories/git_repository_interface.dart';
import '../../workspace/domain/workspace.dart';
import 'entities/package_baseline.dart';
import 'spec.dart';

/// Each package a step of [plan] names, from its pubspec at
/// `git merge-base HEAD origin/dev` (HEAD when that fails).
Future<Map<String, PackageBaseline>> packageBaselines(
  Workspace ws,
  Plan plan, {
  required GitRepositoryInterface git,
}) async {
  final mb = await git.mergeBase('HEAD', 'origin/dev');
  final base = mb.fold((_) => 'HEAD', (v) => v.isEmpty ? 'HEAD' : v);
  final names = {
    for (final chain in plan.chains)
      for (final step in chain.steps) ...step.packages,
  };
  final out = <String, PackageBaseline>{};
  for (final name in names) {
    final dir = ws.packageDir(name);
    if (dir == null) continue;
    final text = (await git.showFile(base, '$dir/pubspec.yaml')).toNullable();
    if (text == null) continue;
    PackageBaseline.fromPubspec(text).fold((_) {}, (b) => out[name] = b);
  }
  return out;
}
