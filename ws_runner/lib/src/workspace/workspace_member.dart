/// One package listed under `workspace:` in the root `pubspec.yaml`.
class WorkspaceMember {
  const WorkspaceMember({
    required this.name,
    required this.dir,
    required this.isFlutter,
    required this.hasTests,
    required this.hasBuildRunner,
    required this.hasL10n,
    required this.workspaceDeps,
  });

  final String name;

  /// Repo-relative, '/'-separated.
  final String dir;
  final bool isFlutter;
  final bool hasTests;
  final bool hasBuildRunner;
  final bool hasL10n;

  /// Names of other members among dependencies and dev dependencies.
  final Set<String> workspaceDeps;
}
