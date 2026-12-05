import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/structure.dart';
import 'package:yaml/yaml.dart';

const Set<String> _sdkExempt = <String>{
  'flutter',
  'flutter_test',
  'flutter_localizations',
  'flutter_web_plugins',
  'integration_test',
};

const Set<String> _toolOnly = <String>{
  'build_runner',
  'build_test',
  'freezed',
  'json_serializable',
  'drift_dev',
  'flutter_launcher_icons',
  'flutter_native_splash',
  'msix',
  'sqlite3_flutter_libs',
  'sqlcipher_flutter_libs',
  'cupertino_icons',
  'intl',
  'lints',
  'protoc_plugin',
};

const List<String> _toolSuffixes = <String>['_builder', '_generator', '_lints'];

const List<String> _runtimeDirs = <String>['lib', 'bin'];
const List<String> _devDirs = <String>[
  'lib',
  'bin',
  'test',
  'integration_test',
  'test_driver',
  'tool',
];

const int _maxIndexedName = 214;

final RegExp _keyLine = RegExp(r'^  ([A-Za-z0-9_]+)\s*:');
final RegExp _allowComment = RegExp(
  r'^\s*#\s*lint-allow:\s*smriti/unused-dependency\b',
);

/// `smriti/unused-dependency`: a pubspec dependency no source imports.
///
/// ponytail: only Dart sources `ws lint` reads count, so a package used
/// solely by generated code must be in the tool-only list or carry a
/// `# lint-allow: smriti/unused-dependency — <reason>` line above its key.
class UnusedDependencyRule extends LintRule {
  Map<String, String> _sources = const <String, String>{};
  Map<String, Set<String>>? _index;

  @override
  String get id => 'smriti/unused-dependency';

  @override
  String get guide => architectureLintGuide;

  @override
  List<String> get covers => const <String>[
    'smriti/unused-dependency',
    'is never imported',
    'unused dependency',
  ];

  @override
  bool get crossFile => true;

  @override
  bool appliesTo(String path) => true;

  @override
  bool reportsOn(String path) =>
      p.posix.basename(path) == 'pubspec.yaml' && path != 'pubspec.yaml';

  @override
  void prepare(Map<String, String> sources) {
    _sources = sources;
    _index = null;
  }

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (p.posix.basename(path) != 'pubspec.yaml' || path == 'pubspec.yaml') {
      return const <LintViolation>[];
    }
    final String dir = p.posix.dirname(path);
    final Object? doc;
    try {
      doc = loadYaml(source);
    } on YamlException {
      return const <LintViolation>[];
    }
    if (doc is! YamlMap) {
      return const <LintViolation>[];
    }
    final List<String> lines = source.split('\n');
    return <LintViolation>[
      ..._section(path, dir, doc, lines, 'dependencies', _runtimeDirs),
      ..._section(path, dir, doc, lines, 'dev_dependencies', _devDirs),
    ];
  }

  List<LintViolation> _section(
    String path,
    String dir,
    YamlMap doc,
    List<String> lines,
    String section,
    List<String> dirs,
  ) {
    final Object? deps = doc[section];
    if (deps is! YamlMap) {
      return const <LintViolation>[];
    }
    final int start = lines.indexOf('$section:');
    if (start < 0) {
      return const <LintViolation>[];
    }
    final String where = section == 'dependencies' ? 'lib/' : 'test/ or tool/';
    final List<LintViolation> out = <LintViolation>[];
    for (int i = start + 1; i < lines.length; i++) {
      final String line = lines[i];
      if (line.isNotEmpty && !line.startsWith(' ') && !line.startsWith('#')) {
        break;
      }
      final RegExpMatch? m = _keyLine.firstMatch(line);
      if (m == null) {
        continue;
      }
      final String name = m.group(1)!;
      if (_exempt(name, deps[name]) ||
          (i > 0 && _allowComment.hasMatch(lines[i - 1])) ||
          _imported(dir, name, dirs)) {
        continue;
      }
      out.add(
        violation(
          path,
          i + 1,
          'dependency "$name" is never imported under $where; remove it',
        ),
      );
    }
    return out;
  }

  bool _exempt(String name, Object? value) =>
      (_sdkExempt.contains(name) && value is YamlMap && value['sdk'] != null) ||
      _toolOnly.contains(name) ||
      _toolSuffixes.any(name.endsWith);

  Map<String, Set<String>> _buildIndex() {
    final Map<String, Set<String>> index = <String, Set<String>>{};
    for (final MapEntry<String, String> e in _sources.entries) {
      if (!e.key.endsWith('.dart')) {
        continue;
      }
      final Set<String> names = _packageNames(e.value);
      if (names.isEmpty) {
        continue;
      }
      int slash = e.key.indexOf('/');
      while (slash >= 0) {
        index
            .putIfAbsent(e.key.substring(0, slash + 1), () => <String>{})
            .addAll(names);
        slash = e.key.indexOf('/', slash + 1);
      }
    }
    return index;
  }

  Set<String> _packageNames(String text) {
    final Set<String> names = <String>{};
    int i = text.indexOf('package:');
    while (i >= 0) {
      final int j = text.indexOf('/', i + 8);
      if (j < 0) {
        break;
      }
      if (j - (i + 8) <= _maxIndexedName) {
        names.add(text.substring(i + 8, j));
      }
      i = text.indexOf('package:', i + 1);
    }
    return names;
  }

  bool _imported(String dir, String name, List<String> dirs) {
    if (name.contains('/') || name.length > _maxIndexedName) {
      return _scanImported(dir, name, dirs);
    }
    final Map<String, Set<String>> index = _index ??= _buildIndex();
    return dirs.any((String d) => index['$dir/$d/']?.contains(name) ?? false);
  }

  bool _scanImported(String dir, String name, List<String> dirs) {
    final String needle = 'package:$name/';
    for (final MapEntry<String, String> e in _sources.entries) {
      if (e.key.endsWith('.dart') &&
          dirs.any((String d) => e.key.startsWith('$dir/$d/')) &&
          e.value.contains(needle)) {
        return true;
      }
    }
    return false;
  }
}
