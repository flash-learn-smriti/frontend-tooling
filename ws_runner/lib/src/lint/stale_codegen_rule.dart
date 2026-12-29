import 'dart:io';

import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/src/io/io_host_files.dart';
import 'package:ws_runner/src/lint/lib_sources.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/workspace/host_files.dart';

// quality-ignore: cohesion — the path and annotation-marker hooks hold no state, and only prepare and check use the registry

final RegExp _libDart = RegExp(r'^((?:apps|packages)/[^/]+/lib)/.+\.dart$');
final RegExp _annotation = RegExp(
  r'^\s*@(?:injectable|lazySingleton|singleton|Injectable|LazySingleton|'
  r'Singleton)\b',
);
final RegExp _diRegistry = RegExp(r'\.(?:config|module)\.dart$');
final RegExp _classDecl = RegExp(r'\bclass\s+([A-Za-z_]\w*)');
final RegExp _word = RegExp(r'\w+');
const List<String> _markers = <String>[
  '@injectable',
  '@lazySingleton',
  '@singleton',
  '@Injectable',
  '@LazySingleton',
  '@Singleton',
];

class _Registry {
  const _Registry(this.paths, this.words);

  final List<String> paths;
  final Set<String> words;
}

/// ponytail: the annotated class is the first declaration after the
/// annotation, skipping only blank and annotation lines; an annotation split
/// over several lines is not followed to its class, and an annotation inside a
/// block comment or a string literal is still matched by its line.
class StaleCodegenRule extends LintRule {
  StaleCodegenRule({this.files = const IoHostFiles()})
    : super(
        id: 'smriti/stale-codegen',
        guide: 'docs/guides/dependency_injection.md#Annotations',
        covers: const <String>[
          'smriti/stale-codegen',
          'regenerate the package',
          '*.config.dart',
          '*.module.dart',
        ],
        crossFile: true,
      );

  final HostFiles files;
  Map<String, String> _sources = const <String, String>{};
  String? _root;
  final Map<String, _Registry> _registries = <String, _Registry>{};

  @override
  bool appliesTo(String path) => _libDart.hasMatch(path);

  @override
  bool reportsOn(String path) => isDartSource(path) && _libDart.hasMatch(path);

  @override
  bool mayReport(String path, String source) =>
      _markers.any((String m) => source.contains(m));

  @override
  Future<void> resolve(
    String root,
    Set<String> targets,
    Map<String, String> sources,
  ) async {
    _root = root;
  }

  @override
  void prepare(Map<String, String> sources) {
    _sources = sources;
    _registries.clear();
  }

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    final String? lib = _libDart.firstMatch(path)?.group(1);
    if (lib == null) {
      return const <LintViolation>[];
    }
    final List<String> lines = source.split('\n');
    final List<LintViolation> out = <LintViolation>[];
    _Registry? registry;
    for (int i = 0; i < lines.length; i++) {
      if (!_annotation.hasMatch(lines[i])) {
        continue;
      }
      final String? name = _classAfter(lines, i);
      if (name == null) {
        continue;
      }
      registry ??= _registries[lib] ??= _load(lib, files);
      if (registry.words.contains(name)) {
        continue;
      }
      out.add(violation(path, i + 1, _message(name, lib, registry)));
    }
    return out;
  }

  static String _message(String name, String lib, _Registry registry) {
    if (registry.paths.isEmpty) {
      return '$name carries an injectable annotation but $lib has no '
          'generated DI config; run just codegen and commit the config';
    }
    return '$name carries an injectable annotation but '
        '${registry.paths.join(', ')} does not register it; run just codegen '
        'and commit the config';
  }

  static String? _classAfter(List<String> lines, int at) {
    for (int i = at; i < lines.length; i++) {
      final String line = lines[i].trim();
      final RegExpMatch? decl = _classDecl.firstMatch(line);
      if (decl != null) {
        return decl.group(1);
      }
      if (i > at && line.isNotEmpty && !line.startsWith('@')) {
        return null;
      }
    }
    return null;
  }

  _Registry _load(String lib, HostFiles files) {
    final Map<String, String> texts = <String, String>{
      for (final MapEntry<String, String> e in _sources.entries)
        if (e.key.startsWith('$lib/') && _diRegistry.hasMatch(e.key))
          e.key: e.value,
    };
    final String? root = _root;
    if (root != null) {
      for (final String path in _configsOnDisk(root, lib, files)) {
        texts.putIfAbsent(
          path,
          () => files.file(p.join(root, path)).readAsStringSync(),
        );
      }
    }
    final Set<String> words = <String>{};
    for (final String text in texts.values) {
      words.addAll(_word.allMatches(text).map((RegExpMatch m) => m.group(0)!));
    }
    final List<String> paths = texts.keys.toList()..sort();
    return _Registry(paths, words);
  }

  static Iterable<String> _configsOnDisk(
    String root,
    String lib,
    HostFiles files,
  ) sync* {
    final Directory dir = files.directory(p.join(root, lib));
    if (!dir.existsSync()) {
      return;
    }
    for (final FileSystemEntity e in dir.listSync(recursive: true)) {
      if (e is File && _diRegistry.hasMatch(e.path)) {
        if (rootRelative(root, e.path, files: files) case final String rel) {
          yield rel;
        }
      }
    }
  }
}
