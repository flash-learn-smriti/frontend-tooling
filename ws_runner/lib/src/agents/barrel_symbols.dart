import 'package:path/path.dart' as p;
import 'package:ws_runner/src/agents/export_walker.dart';
import 'package:ws_runner/src/lint/lib_sources.dart';
import 'package:yaml/yaml.dart';

List<String> barrelLines(String packageDir, Map<String, String> files) {
  final String libPrefix = '$packageDir/lib/';
  final String ownName =
      _nameOf(files['$packageDir/pubspec.yaml'] ?? '') ??
      p.posix.basename(packageDir);
  final List<String> libs =
      files.keys
          .where((String key) => _isPublicLibrary(key, libPrefix))
          .map((String key) => key.substring(libPrefix.length))
          .toList()
        ..sort();
  final List<String> lines = <String>[];
  for (final String lib in libs) {
    final ExportWalker resolver = ExportWalker(packageDir, ownName, files);
    final Set<String> symbols = resolver.namesOf('$libPrefix$lib');
    lines.add('- `lib/$lib`: ${_describe(symbols, resolver.reexports)}');
  }
  return lines;
}

String depsLine(String packageDir, Map<String, String> files) {
  final Set<String> members = files.entries
      .where(
        (MapEntry<String, String> e) =>
            p.posix.basename(e.key) == 'pubspec.yaml',
      )
      .map((MapEntry<String, String> e) => _nameOf(e.value))
      .whereType<String>()
      .toSet();
  final Object? deps = _yamlMap(
    files['$packageDir/pubspec.yaml'] ?? '',
  )['dependencies'];
  final List<String> names = deps is Map
      ? (deps.keys.map((Object? k) => '$k').where(members.contains).toList()
          ..sort())
      : <String>[];
  if (names.isEmpty) {
    return 'Deps: none.';
  }
  return 'Deps: ${names.map((String n) => '`$n`').join(', ')}.';
}

bool _isPublicLibrary(String key, String libPrefix) {
  if (!key.startsWith(libPrefix) || !key.endsWith('.dart')) {
    return false;
  }
  return !key.substring(libPrefix.length).contains('/') &&
      !isGeneratedDart(key);
}

String _describe(Set<String> symbols, List<String> reexports) {
  final List<String> sorted = symbols.toList()..sort();
  final List<String> parts = <String>[
    if (sorted.isNotEmpty) sorted.map((String s) => '`$s`').join(', '),
    if (reexports.isNotEmpty) 're-exports ${reexports.join(', ')}',
  ];
  return parts.isEmpty ? 'none' : parts.join('; ');
}

Map<Object?, Object?> _yamlMap(String text) {
  final Object? doc = loadYaml(text);
  return doc is Map<Object?, Object?> ? doc : const <Object?, Object?>{};
}

String? _nameOf(String pubspec) => _yamlMap(pubspec)['name']?.toString();
