import 'dart:io';
import 'dart:isolate';

import 'package:path/path.dart' as p;
import 'package:ws_runner/src/workspace/load_workspace.dart';
import 'package:ws_runner/src/workspace/workspace_member.dart';

final RegExp _generatedSuffix = RegExp(
  r'\.(g|freezed|gr|config|module|mocks?|steps|pb|pbenum|pbjson|pbgrpc|pbserver)\.dart$',
);
final RegExp _l10nOutput = RegExp(r'/lib/l10n/[^/]+\.dart$');
final RegExp _wsBundle = RegExp(r'(^|/)\.ws_bundle_\d+\.dart$');
final RegExp _driftSchemas = RegExp('/test/drift/.+/generated/');

/// Whether the root-relative [path] is generated Dart: build_runner, freezed,
/// injectable, auto_route, drift (with its `test/drift/**/generated/` schema
/// dumps), protoc and mock output, `ws test`'s `.ws_bundle_N.dart` entrypoints, or `flutter gen-l10n`'s `lib/l10n/`.
bool isGeneratedDart(String path) =>
    _generatedSuffix.hasMatch(path) ||
    _l10nOutput.hasMatch(path) ||
    _driftSchemas.hasMatch(path) ||
    _wsBundle.hasMatch(path);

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
  if (p.isWithin(base, abs)) {
    return p.relative(abs, from: base).replaceAll(r'\', '/');
  }
  final String? physical = _physical(base);
  if (physical != null && p.isWithin(physical, abs)) {
    return p.relative(abs, from: physical).replaceAll(r'\', '/');
  }
  return null;
}

String? _physical(String dir) {
  try {
    return Directory(dir).resolveSymbolicLinksSync();
  } on FileSystemException {
    return null;
  }
}

/// Every [isLintSource] file under [dir], keyed by path relative to [root].
/// Skips `build/`, `.dart_tool/` and hidden directories.
Map<String, String> readDartSources(String root, String dir) {
  final Map<String, String> out = <String, String>{};
  final Directory start = Directory(dir);
  final String? prefix = p.equals(p.absolute(root), p.absolute(dir))
      ? ''
      : rootRelative(root, dir);
  if (prefix == null || !start.existsSync()) {
    return out;
  }
  final String separator = Platform.pathSeparator;
  void walk(String path, String rel) {
    for (final FileSystemEntity e in Directory(
      path,
    ).listSync(followLinks: false)) {
      final String full = e.path;
      final String name = full.substring(full.lastIndexOf(separator) + 1);
      if (e is Directory) {
        if (name == 'build' || name.startsWith('.')) {
          continue;
        }
        walk(full, rel.isEmpty ? name : '$rel/$name');
      } else if (e is File) {
        final String entry = rel.isEmpty ? name : '$rel/$name';
        if (isLintSource(entry)) {
          out[entry] = e.readAsStringSync();
        }
      }
    }
  }

  walk(start.path, prefix);
  return out;
}

/// [readDartSources] over every workspace member listed in [root]'s
/// `pubspec.yaml`.
Map<String, String> readLintSources(String root) => <String, String>{
  for (final WorkspaceMember m in loadWorkspace(root))
    ...readDartSources(root, p.join(root, m.dir)),
};

/// [readLintSources] with each member read in its own isolate; the same keys,
/// values and order.
Future<Map<String, String>> readLintSourcesParallel(String root) async {
  final List<String> dirs = <String>[
    for (final WorkspaceMember m in loadWorkspace(root)) p.join(root, m.dir),
  ];
  final List<Map<String, String>> parts = await Future.wait(
    <Future<Map<String, String>>>[
      for (final String dir in dirs)
        Isolate.run(() => readDartSources(root, dir)),
    ],
  );
  return <String, String>{
    for (final Map<String, String> part in parts) ...part,
  };
}
