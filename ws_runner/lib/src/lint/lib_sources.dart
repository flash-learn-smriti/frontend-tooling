import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:ws_runner/src/workspace/load_workspace.dart';
import 'package:ws_runner/src/workspace/workspace_member.dart';

final RegExp _generatedSuffix = RegExp(
  r'\.(g|freezed|gr|config|module|mocks?|steps|pb|pbenum|pbjson|pbgrpc|pbserver)\.dart$',
);
final RegExp _l10nOutput = RegExp(r'/lib/l10n/[^/]+\.dart$');
final RegExp _driftSchemas = RegExp('/test/drift/.+/generated/');

/// Whether the root-relative [path] is generated Dart: build_runner, freezed,
/// injectable, auto_route, drift (with its `test/drift/**/generated/` schema
/// dumps), protoc and mock output, or `flutter gen-l10n`'s `lib/l10n/`.
bool isGeneratedDart(String path) =>
    _generatedSuffix.hasMatch(path) ||
    _l10nOutput.hasMatch(path) ||
    _driftSchemas.hasMatch(path);

const Set<String> _structureFiles = <String>{
  'analysis_options.yaml',
  'pubspec.yaml',
  'AGENTS.md',
  'README.md',
  '.gitkeep',
  'dart_test.yaml',
  'l10n.yaml',
};

/// Whether a rule may see the root-relative [path]: hand-written Dart, an
/// ARB file, or a file the structure rules read (`analysis_options.yaml`,
/// `pubspec.yaml`, `AGENTS.md`, `README.md`, `.gitkeep`, `dart_test.yaml`,
/// `l10n.yaml`).
bool isLintSource(String path) =>
    (path.endsWith('.dart') && !isGeneratedDart(path)) ||
    path.endsWith('.arb') ||
    _structureFiles.contains(p.posix.basename(path));

/// Whether the root-relative [path] is hand-written Dart.
bool isDartSource(String path) =>
    path.endsWith('.dart') && !isGeneratedDart(path);

/// [path] relative to [root] with `/` separators, or `null` outside it.
String? rootRelative(String root, String path) {
  final String abs = p.normalize(p.absolute(path));
  final String base = p.normalize(p.absolute(root));
  if (!p.isWithin(base, abs)) {
    return null;
  }
  return p.relative(abs, from: base).replaceAll(r'\', '/');
}

/// Every [isLintSource] file under [dir], keyed by path relative to [root].
/// Skips `build/`, `.dart_tool/` and hidden directories.
Map<String, String> readDartSources(String root, String dir) {
  final Map<String, String> out = <String, String>{};
  void walk(Directory d) {
    for (final FileSystemEntity e in d.listSync(followLinks: false)) {
      final String name = p.basename(e.path);
      if (e is Directory) {
        if (name == 'build' || name.startsWith('.')) {
          continue;
        }
        walk(e);
      } else if (e is File) {
        final String? rel = rootRelative(root, e.path);
        if (rel != null && isLintSource(rel)) {
          out[rel] = e.readAsStringSync();
        }
      }
    }
  }

  final Directory d = Directory(dir);
  if (d.existsSync()) {
    walk(d);
  }
  return out;
}

/// [readDartSources] over every workspace member listed in [root]'s
/// `pubspec.yaml`.
Map<String, String> readLintSources(String root) => <String, String>{
  for (final WorkspaceMember m in loadWorkspace(root))
    ...readDartSources(root, p.join(root, m.dir)),
};
