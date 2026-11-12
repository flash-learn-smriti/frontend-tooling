import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import 'workspace_member.dart';

/// Reads the members listed under `workspace:` in [root]'s `pubspec.yaml`.
List<WorkspaceMember> loadWorkspace(String root) {
  final rootPubspec = _readYaml(p.join(root, 'pubspec.yaml'));
  final dirs = [
    for (final d in (rootPubspec['workspace'] as YamlList? ?? YamlList()))
      p.posix.normalize((d as String).replaceAll(r'\', '/')),
  ];
  final pubspecs = {
    for (final dir in dirs) dir: _readYaml(p.join(root, dir, 'pubspec.yaml')),
  };
  final names = {for (final e in pubspecs.values) e['name'] as String};

  return [
    for (final MapEntry(key: dir, value: spec) in pubspecs.entries)
      () {
        final deps = _keys(spec['dependencies']);
        final devDeps = _keys(spec['dev_dependencies']);
        final self = spec['name'] as String;
        return WorkspaceMember(
          name: self,
          dir: dir,
          isFlutter: _isFlutter(spec['dependencies']),
          hasTests: Directory(p.join(root, dir, 'test')).existsSync(),
          hasBuildRunner: devDeps.contains('build_runner'),
          hasL10n: File(p.join(root, dir, 'l10n.yaml')).existsSync(),
          workspaceDeps: {
            ...deps,
            ...devDeps,
          }.where((n) => n != self && names.contains(n)).toSet(),
        );
      }(),
  ];
}

/// Members with a `test/` dir, sorted by name.
List<WorkspaceMember> testMembers(List<WorkspaceMember> members) =>
    members.where((m) => m.hasTests).toList()
      ..sort((a, b) => a.name.compareTo(b.name));

YamlMap _readYaml(String path) =>
    loadYaml(File(path).readAsStringSync()) as YamlMap;

Set<String> _keys(Object? section) =>
    section is YamlMap ? section.keys.cast<String>().toSet() : const {};

bool _isFlutter(Object? deps) =>
    deps is YamlMap &&
    deps['flutter'] is YamlMap &&
    (deps['flutter'] as YamlMap)['sdk'] == 'flutter';
