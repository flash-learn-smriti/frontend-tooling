library;

import 'dart:convert';

import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/native_assets.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/retry.dart' show transientText;
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

import 'package:path/path.dart' as p;
import 'package:ws_runner/ws_runner.dart' show HostLayout;
import 'package:yaml/yaml.dart';

// quality-ignore: parameter-count — deps wires independent injected collaborators clock, host and git with the sdk and selfHosting options.

const List<String> _sections = <String>[
  'dependencies',
  'dev_dependencies',
  'dependency_overrides',
];

Future<List<String>> pubspecProblems(
  Workspace ws, {
  required GitRepositoryInterface git,
  String base = 'HEAD',
  bool selfHosting = false,
}) async {
  final String root = ws.files.resolveLinks(ws.root).orThrow();
  final _PubspecScan scan = _PubspecScan(ws, git, base, root, <String>[
    for (final String d in <String>['packages', 'apps']) p.join(root, d),
  ]);
  return scan.run(_queueSeeds(ws, selfHosting: selfHosting));
}

List<String> _queueSeeds(Workspace ws, {required bool selfHosting}) => <String>[
  '.',
  if (selfHosting && !p.isAbsolute(HostProfile.current.agentctlDir))
    HostProfile.current.agentctlDir,
  for (final String r in HostLayout.codeRoots)
    ..._childDirs(ws, r.substring(0, r.length - 1)),
];

Iterable<String> _childDirs(Workspace ws, String dir) sync* {
  if (!ws.files.exists(ws.abs(dir))) {
    return;
  }
  for (final FileEntry e in ws.files.list(ws.abs(dir)).orThrow()) {
    if (e.type == EntryType.directory) {
      yield p.posix.join(dir, p.basename(e.path));
    }
  }
}

class _PubspecScan {
  _PubspecScan(this._ws, this._git, this._base, this._root, this._inside);

  final Workspace _ws;
  final GitRepositoryInterface _git;
  final String _base;
  final String _root;
  final List<String> _inside;
  final List<String> _problems = <String>[];

  Future<List<String>> run(List<String> seeds) async {
    final List<String> queue = List<String>.of(seeds);
    final Set<String> seen = <String>{};
    while (queue.isNotEmpty) {
      final String dir = queue.removeAt(0);
      if (seen.add(dir)) {
        queue.addAll(await _scanDir(dir));
      }
    }
    return _problems;
  }

  Future<String?> _atBase(String rel) async {
    return (await _git.showFile(_base, rel)).getOrElse((_) => null);
  }

  Future<List<String>> _scanDir(String dir) async {
    await _checkOverrides(dir);
    final String rel = p.posix.normalize('$dir/pubspec.yaml');
    if (!_ws.exists(rel)) {
      return <String>[];
    }
    final String now = _ws.read(rel);
    final String? was = await _atBase(rel);
    if (now == was) {
      return _pathTargets(_ws.files, _parse(now), dir, _root, _inside).toList();
    }
    if (dir == '.') {
      _problems.add('pubspec.yaml: the workspace root pubspec changed');
      return <String>[];
    }
    final Map<Object?, Object?>? current = _parse(now);
    if (current == null) {
      _problems.add('$rel: not a valid pubspec');
      return <String>[];
    }
    final Map<Object?, Object?> before =
        _parse(was ?? '') ?? const <Object?, Object?>{};
    return _checkChanged(dir, rel, current, before);
  }

  Future<void> _checkOverrides(String dir) async {
    final String overrides = p.posix.normalize('$dir/pubspec_overrides.yaml');
    if (_ws.exists(overrides) &&
        _ws.read(overrides) != await _atBase(overrides)) {
      _problems.add('$overrides: pub must not read overrides an agent wrote');
    }
  }

  List<String> _checkChanged(
    String dir,
    String rel,
    Map<Object?, Object?> current,
    Map<Object?, Object?> before,
  ) {
    final List<String> targets = <String>[];
    if (current['dependency_overrides'] != null &&
        before['dependency_overrides'] == null) {
      _problems.add('$rel: a new dependency_overrides section');
    }
    for (final String section in _sections) {
      final Object? entries = current[section];
      if (entries == null) {
        continue;
      }
      if (entries is! Map) {
        _problems.add('$rel: $section (not a map)');
        continue;
      }
      final Map<Object?, Object?> old = _sectionOf(before, section);
      for (final MapEntry<Object?, Object?> entry in entries.entries) {
        final String? target = _checkEntry(dir, rel, section, entry, old);
        if (target != null) {
          targets.add(target);
        }
      }
    }
    return targets;
  }

  String? _checkEntry(
    String dir,
    String rel,
    String section,
    MapEntry<Object?, Object?> entry,
    Map<Object?, Object?> old,
  ) {
    final Object? key = entry.key;
    final Object? value = entry.value;
    final String? target = _pathTarget(_ws.files, value, dir, _root, _inside);
    if (old.containsKey(key) && jsonEncode(old[key]) == jsonEncode(value)) {
      return target;
    }
    final String? why = _refused(value, target);
    if (why != null) {
      _problems.add('$rel: $section.$key ($why)');
    }
    return target;
  }
}

Map<Object?, Object?> _sectionOf(
  Map<Object?, Object?> pubspec,
  String section,
) => pubspec[section] is Map
    ? pubspec[section]! as Map<Object?, Object?>
    : const <Object?, Object?>{};

Map<Object?, Object?>? _parse(String text) {
  try {
    final dynamic doc = loadYaml(text);
    if (doc == null) {
      return const <Object?, Object?>{};
    }
    return doc is Map ? doc : null;
  } on YamlException {
    return null;
  }
}

String? _refused(Object? value, String? target) {
  if (value == null || value is String) {
    return null;
  }
  if (value is! Map) {
    return 'not a version constraint or a source';
  }
  if (value.length == 1) {
    final Object? key = value.keys.single;
    if (key == 'path') {
      return target == null
          ? 'path outside ${HostLayout.codeRoots.join(' and ')}'
          : null;
    }
    if (_isAllowedSingleKey(value)) {
      return null;
    }
  }
  return _sourceRefusal(value);
}

bool _isAllowedSingleKey(Map<dynamic, dynamic> value) =>
    switch (value.keys.single) {
      'sdk' => value['sdk'] == 'flutter' || value['sdk'] == 'dart',
      'workspace' => value['workspace'] == true,
      _ => false,
    };

String _sourceRefusal(Map<dynamic, dynamic> value) {
  for (final String source in <String>['git', 'hosted', 'path', 'sdk']) {
    if (value.containsKey(source)) {
      return '$source source';
    }
  }
  return 'unsupported source';
}

String? _pathTarget(
  FileStore files,
  Object? value,
  String dir,
  String root,
  List<String> inside,
) {
  if (value is! Map || value['path'] is! String) {
    return null;
  }
  final String from = files.resolveLinks(p.join(root, dir)).orThrow();
  final String abs = p.normalize(p.join(from, value['path'] as String));
  if (files.type(abs) != EntryType.directory) {
    return null;
  }
  final String real = files.resolveLinks(abs).orThrow();
  if (!inside.any((String d) => p.isWithin(d, real))) {
    return null;
  }
  return p.relative(real, from: root);
}

Iterable<String> _pathTargets(
  FileStore files,
  Map<Object?, Object?>? pubspec,
  String dir,
  String root,
  List<String> inside,
) sync* {
  for (final String section in _sections) {
    final Object? entries = pubspec?[section];
    if (entries is! Map) {
      continue;
    }
    for (final dynamic value in entries.values) {
      final String? target = _pathTarget(files, value, dir, root, inside);
      if (target != null) {
        yield target;
      }
    }
  }
}

Future<GateResult> deps(
  Workspace ws, {
  required Clock clock,
  required HostEnvironment host,
  required GitRepositoryInterface git,
  String? sdk,
  bool selfHosting = false,
}) async {
  final List<String> problems = await pubspecProblems(
    ws,
    selfHosting: selfHosting,
    git: git,
  );
  if (problems.isNotEmpty) {
    return GateResult(
      'deps',
      ok: false,
      summary: 'a pubspec declares a dependency source agents may not add',
      data: <String, Object?>{'problems': problems},
    );
  }
  final Recipe resolve = HostProfile.current.commands.deps;
  final ProcResult r = await ws.runWithEnv(
    resolve.executable,
    resolve.arguments,
    env: <String, String>{if (sdk != null) 'PATH': '$sdk/bin:${host['PATH']}'},
  );
  if (!r.ok) {
    return GateResult(
      'deps',
      ok: false,
      summary: '$resolve failed',
      data: <String, Object?>{
        'tail': tail(r.output, 15),
        if (transientText(r.output)) 'transient': true,
      },
    );
  }
  markResolved(ws, clock: clock);
  await seedNativeAssets(ws, git);
  return GateResult('deps', ok: true, summary: 'Dependencies resolved.');
}

/// ponytail: Touches the lock after a successful get, because pub and `dart
/// run` re-resolve online whenever a pubspec is newer than the lock or the lock
/// is newer than the config.
void markResolved(Workspace ws, {required Clock clock}) {
  final DateTime now = clock.now();
  for (final String f in <String>[
    'pubspec.lock',
    '.dart_tool/package_config.json',
    '.dart_tool/package_graph.json',
  ]) {
    final String path = ws.abs(f);
    if (ws.files.exists(path)) {
      ws.files.setModified(path, now).orThrow();
    }
  }
}

bool dependenciesStale(Workspace ws) {
  final EntryStat config = ws.files.stat(
    ws.abs('.dart_tool/package_config.json'),
  );
  if (config.type == EntryType.notFound) {
    return true;
  }
  final List<String> specs = <String>[
    ws.abs('pubspec.yaml'),
    ws.abs('pubspec.lock'),
    ..._packageManifests(ws),
    for (final String member in _workspaceMembers(ws))
      ws.abs('$member/pubspec.yaml'),
  ];
  return specs.any((String path) {
    final EntryStat s = ws.files.stat(path);
    return s.type != EntryType.notFound && s.modified.isAfter(config.modified);
  });
}

Iterable<String> _packageManifests(Workspace ws) sync* {
  for (final String dir in <String>['packages', 'apps']) {
    if (!ws.files.exists(ws.abs(dir))) {
      continue;
    }
    for (final FileEntry pkg in ws.files.list(ws.abs(dir)).orThrow()) {
      if (pkg.type == EntryType.directory) {
        yield '${pkg.path}/pubspec.yaml';
      }
    }
  }
}

List<String> _workspaceMembers(Workspace ws) {
  if (!ws.exists('pubspec.yaml')) {
    return const <String>[];
  }
  final dynamic root = loadYaml(ws.read('pubspec.yaml'));
  final dynamic members = root is YamlMap ? root['workspace'] : null;
  return members is YamlList
      ? <String>[for (final dynamic m in members) '$m']
      : const <String>[];
}
