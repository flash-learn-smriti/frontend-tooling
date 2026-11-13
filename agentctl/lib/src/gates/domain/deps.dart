/// `agentctl deps`: validate the pubspecs, then `flutter pub get` outside the
/// sandbox. Agents have no network (W59), so this is how their pubspec edits
/// resolve, and the orchestrator resolves through it too: pub get is the only
/// thing that runs unsandboxed on agent input, and never before
/// [pubspecProblems] found nothing.
library;

import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import '../../core/failure_bridge.dart';
import '../../core/result.dart';
import '../../workspace/domain/clock.dart';
import '../../workspace/domain/file_store.dart';
import '../../workspace/domain/host_environment.dart';
import '../../workspace/domain/native_assets.dart';
import '../../workspace/domain/repositories/git_repository_interface.dart';
import '../../workspace/domain/retry.dart' show transientText;
import '../../workspace/domain/shell.dart';
import '../../workspace/domain/workspace.dart';

const _sections = ['dependencies', 'dev_dependencies', 'dependency_overrides'];

/// Dependency entries that differ from [base] and name a source agents may
/// not add, as `<pubspec>: <section>.<name> (<why>)`. Allowed: a version
/// constraint, `{sdk: flutter|dart}`, `{workspace: true}`, and a `path:` that
/// resolves inside `packages/` or `apps/`. A changed root pubspec, any
/// `pubspec_overrides.yaml` that differs from [base], a new
/// `dependency_overrides` section and an unparsable pubspec are problems too.
/// With [selfHosting], `tool/agentctl` is read like a package.
Future<List<String>> pubspecProblems(
  Workspace ws, {
  String base = 'HEAD',
  bool selfHosting = false,
  required GitRepositoryInterface git,
}) async {
  final root = ws.files.resolveLinks(ws.root).orThrow();
  final inside = [
    for (final d in ['packages', 'apps']) p.join(root, d),
  ];
  final problems = <String>[];
  Future<String?> atBase(String rel) async {
    return (await git.showFile(base, rel)).getOrElse((_) => null);
  }

  // Package directories pub may read: every child of packages/ and apps/
  // (ignored ones included), and every path dependency's target.
  final queue = [
    '.',
    if (selfHosting) 'tool/agentctl',
    for (final d in ['packages', 'apps'])
      if (ws.files.exists(ws.abs(d)))
        for (final e in ws.files.list(ws.abs(d)).orThrow())
          if (e.type == EntryType.directory)
            p.posix.join(d, p.basename(e.path)),
  ];
  final seen = <String>{};
  while (queue.isNotEmpty) {
    final dir = queue.removeAt(0);
    if (!seen.add(dir)) continue;
    final overrides = p.posix.normalize('$dir/pubspec_overrides.yaml');
    if (ws.exists(overrides) && ws.read(overrides) != await atBase(overrides)) {
      problems.add('$overrides: pub must not read overrides an agent wrote');
    }
    final rel = p.posix.normalize('$dir/pubspec.yaml');
    if (!ws.exists(rel)) continue;
    final now = ws.read(rel);
    final was = await atBase(rel);
    if (now == was) {
      // Unchanged, but a path target's own pubspec may not be.
      queue.addAll(_pathTargets(ws.files, _parse(now), dir, root, inside));
      continue;
    }
    if (dir == '.') {
      problems.add('pubspec.yaml: the workspace root pubspec changed');
      continue;
    }
    final current = _parse(now);
    if (current == null) {
      problems.add('$rel: not a valid pubspec');
      continue;
    }
    final before = _parse(was ?? '') ?? const {};
    if (current['dependency_overrides'] != null &&
        before['dependency_overrides'] == null) {
      problems.add('$rel: a new dependency_overrides section');
    }
    for (final section in _sections) {
      final entries = current[section];
      if (entries == null) continue;
      if (entries is! Map) {
        problems.add('$rel: $section (not a map)');
        continue;
      }
      final old = before[section] is Map
          ? before[section] as Map
          : const <Object?, Object?>{};
      for (final MapEntry(:key, :value) in entries.entries) {
        final target = _pathTarget(ws.files, value, dir, root, inside);
        if (target != null) queue.add(target);
        if (old.containsKey(key) && jsonEncode(old[key]) == jsonEncode(value)) {
          continue;
        }
        final why = _refused(value, target);
        if (why != null) problems.add('$rel: $section.$key ($why)');
      }
    }
  }
  return problems;
}

/// The pubspec as a map; null when it isn't one.
Map<Object?, Object?>? _parse(String text) {
  try {
    final doc = loadYaml(text);
    if (doc == null) return const {};
    return doc is Map ? doc : null;
  } on YamlException {
    return null;
  }
}

/// Why [value] is not an allowed source, or null. [target] is its resolved
/// path inside the workspace, if it has one.
String? _refused(Object? value, String? target) {
  if (value == null || value is String) return null;
  if (value is! Map) return 'not a version constraint or a source';
  if (value.length == 1) {
    switch (value.keys.single) {
      case 'sdk' when value['sdk'] == 'flutter' || value['sdk'] == 'dart':
        return null;
      case 'workspace' when value['workspace'] == true:
        return null;
      case 'path':
        return target == null ? 'path outside packages/ and apps/' : null;
    }
  }
  for (final source in ['git', 'hosted', 'path', 'sdk']) {
    if (value.containsKey(source)) return '$source source';
  }
  return 'unsupported source';
}

/// [value]'s `path:` as a directory relative to the root, when it resolves
/// (symlinks followed) inside [inside]; else null.
String? _pathTarget(
  FileStore files,
  Object? value,
  String dir,
  String root,
  List<String> inside,
) {
  if (value is! Map || value['path'] is! String) return null;
  final from = files.resolveLinks(p.join(root, dir)).orThrow();
  final abs = p.normalize(p.join(from, value['path'] as String));
  if (files.type(abs) != EntryType.directory) return null;
  final real = files.resolveLinks(abs).orThrow();
  if (!inside.any((d) => p.isWithin(d, real))) return null;
  return p.relative(real, from: root);
}

Iterable<String> _pathTargets(
  FileStore files,
  Map<Object?, Object?>? pubspec,
  String dir,
  String root,
  List<String> inside,
) sync* {
  for (final section in _sections) {
    final entries = pubspec?[section];
    if (entries is! Map) continue;
    for (final value in entries.values) {
      final target = _pathTarget(files, value, dir, root, inside);
      if (target != null) yield target;
    }
  }
}

/// [pubspecProblems], then — only when there are none — `flutter pub get` at
/// the root with [sdk]'s `bin` first on PATH (PATH as is when null).
/// [selfHosting] is the run's flag, for [pubspecProblems].
Future<GateResult> deps(
  Workspace ws, {
  String? sdk,
  bool selfHosting = false,
  required Clock clock,
  required HostEnvironment host,
  required GitRepositoryInterface git,
}) async {
  final problems = await pubspecProblems(
    ws,
    selfHosting: selfHosting,
    git: git,
  );
  if (problems.isNotEmpty) {
    return GateResult(
      'deps',
      ok: false,
      summary: 'a pubspec declares a dependency source agents may not add',
      data: {'problems': problems},
    );
  }
  final r = await ws.runWithEnv(
    'flutter',
    ['pub', 'get'],
    env: {if (sdk != null) 'PATH': '$sdk/bin:${host['PATH']}'},
  );
  if (!r.ok) {
    return GateResult(
      'deps',
      ok: false,
      summary: 'flutter pub get failed',
      data: {
        'tail': tail(r.output, 15),
        if (transientText(r.output)) 'transient': true,
      },
    );
  }
  markResolved(ws, clock: clock);
  await seedNativeAssets(ws, git);
  return GateResult('deps', ok: true, summary: 'Dependencies resolved.');
}

/// pub leaves `pubspec.lock` and the package config untouched when the
/// resolution didn't change, and `dart run` re-resolves (online) while a
/// pubspec is newer than the lock or the lock newer than the config. After a
/// successful get the resolution is current, so say so.
void markResolved(Workspace ws, {required Clock clock}) {
  final now = clock.now();
  for (final f in [
    'pubspec.lock',
    '.dart_tool/package_config.json',
    '.dart_tool/package_graph.json',
  ]) {
    final path = ws.abs(f);
    if (ws.files.exists(path)) ws.files.setModified(path, now).orThrow();
  }
}

/// True when a pubspec or the lock is newer than the resolved package config
/// — pub's own rule for re-resolving, which a gate sandbox without network
/// can't do.
bool dependenciesStale(Workspace ws) {
  final config = ws.files.stat(ws.abs('.dart_tool/package_config.json'));
  if (config.type == EntryType.notFound) return true;
  final specs = [
    ws.abs('pubspec.yaml'),
    ws.abs('pubspec.lock'),
    for (final dir in ['packages', 'apps'])
      if (ws.files.exists(ws.abs(dir)))
        for (final pkg in ws.files.list(ws.abs(dir)).orThrow())
          if (pkg.type == EntryType.directory) '${pkg.path}/pubspec.yaml',
    for (final member in _workspaceMembers(ws)) ws.abs('$member/pubspec.yaml'),
  ];
  return specs.any((path) {
    final s = ws.files.stat(path);
    return s.type != EntryType.notFound && s.modified.isAfter(config.modified);
  });
}

/// The root pubspec's `workspace:` entries — `tool/agentctl` is one, outside
/// `packages/` and `apps/`.
List<String> _workspaceMembers(Workspace ws) {
  if (!ws.exists('pubspec.yaml')) return const [];
  final root = loadYaml(ws.read('pubspec.yaml'));
  final members = root is YamlMap ? root['workspace'] : null;
  return members is YamlList ? [for (final m in members) '$m'] : const [];
}
