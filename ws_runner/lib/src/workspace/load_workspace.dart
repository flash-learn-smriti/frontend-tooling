import 'package:path/path.dart' as p;
import 'package:ws_runner/src/io/io_host_files.dart';
import 'package:ws_runner/src/workspace/host_files.dart';
import 'package:ws_runner/src/workspace/workspace_member.dart';
import 'package:yaml/yaml.dart';

/// Reads the members listed under `workspace:` in [root]'s `pubspec.yaml`.
List<WorkspaceMember> loadWorkspace(
  String root, {
  HostFiles files = const IoHostFiles(),
}) {
  final YamlMap rootPubspec = _readYaml(
    p.join(root, 'pubspec.yaml'),
    files: files,
  );
  final List<String> dirs = <String>[
    for (final dynamic d
        in (rootPubspec['workspace'] as YamlList? ?? YamlList()))
      p.posix.normalize((d as String).replaceAll(r'\', '/')),
  ];
  final Map<String, YamlMap> pubspecs = <String, YamlMap>{
    for (final String dir in dirs)
      dir: _readYaml(p.join(root, dir, 'pubspec.yaml'), files: files),
  };
  final Set<String> names = <String>{
    for (final YamlMap e in pubspecs.values) e['name'] as String,
  };

  return <WorkspaceMember>[
    for (final MapEntry<String, YamlMap>(key: String dir, value: YamlMap spec)
        in pubspecs.entries)
      () {
        final Set<String> deps = _keys(spec['dependencies']);
        final Set<String> devDeps = _keys(spec['dev_dependencies']);
        final String self = spec['name'] as String;
        return WorkspaceMember(
          name: self,
          dir: dir,
          isFlutter: _isFlutter(spec['dependencies']),
          hasTests: files.directory(p.join(root, dir, 'test')).existsSync(),
          hasBuildRunner: devDeps.contains('build_runner'),
          hasL10n: files.file(p.join(root, dir, 'l10n.yaml')).existsSync(),
          workspaceDeps: <String>{
            ...deps,
            ...devDeps,
          }.where((String n) => n != self && names.contains(n)).toSet(),
        );
      }(),
  ];
}

/// Members with a `test/` dir, sorted by name.
List<WorkspaceMember> testMembers(List<WorkspaceMember> members) =>
    members.where((WorkspaceMember m) => m.hasTests).toList()..sort(
      (WorkspaceMember a, WorkspaceMember b) => a.name.compareTo(b.name),
    );

YamlMap _readYaml(String path, {required HostFiles files}) =>
    loadYaml(files.file(path).readAsStringSync()) as YamlMap;

Set<String> _keys(Object? section) =>
    section is YamlMap ? section.keys.cast<String>().toSet() : const <String>{};

bool _isFlutter(Object? deps) =>
    deps is YamlMap &&
    deps['flutter'] is YamlMap &&
    (deps['flutter'] as YamlMap)['sdk'] == 'flutter';
