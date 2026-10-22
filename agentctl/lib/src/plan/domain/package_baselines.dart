import '../../spec.dart';
import '../../workspace.dart';
import 'entities/package_baseline.dart';

/// Each package a step of [plan] names, from its pubspec at
/// `git merge-base HEAD origin/dev` (HEAD when that fails).
Future<Map<String, PackageBaseline>> packageBaselines(
  Workspace ws,
  Plan plan,
) async {
  final mb = await ws.git(['merge-base', 'HEAD', 'origin/dev']);
  final base = mb.exitCode == 0 && mb.stdout.trim().isNotEmpty
      ? mb.stdout.trim()
      : 'HEAD';
  final names = {
    for (final chain in plan.chains)
      for (final step in chain.steps) ...step.packages,
  };
  final out = <String, PackageBaseline>{};
  for (final name in names) {
    final dir = ws.packageDir(name);
    if (dir == null) continue;
    final shown = await ws.git(['show', '$base:$dir/pubspec.yaml']);
    if (shown.exitCode != 0) continue;
    PackageBaseline.fromPubspec(shown.stdout)
        .fold((_) {}, (b) => out[name] = b);
  }
  return out;
}
