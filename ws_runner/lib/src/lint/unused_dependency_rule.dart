import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/pubspec_sections.dart';
import 'package:ws_runner/src/lint/structure.dart';
import 'package:yaml/yaml.dart';

// quality-ignore: cohesion — appliesTo is constantly true and reads no rule state, so it cannot join the group that owns the source index

const Set<String> _sdkExempt = <String>{
  'flutter',
  'flutter_test',
  'flutter_localizations',
  'flutter_web_plugins',
  'integration_test',
};

const Set<String> _baseToolOnly = <String>{
  'build_runner',
  'build_test',
  'lints',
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

const Map<String, String> _sectionWhere = <String, String>{
  'dependencies': 'lib/',
  'dev_dependencies': 'test/ or tool/',
};

const int _maxIndexedName = 214;

final RegExp _allowComment = RegExp(
  r'^\s*#\s*lint-allow:\s*smriti/unused-dependency\b',
);

/// `smriti/unused-dependency`: a pubspec dependency no source imports.
///
/// ponytail: only Dart sources `ws lint` reads count, so a package used
/// solely by generated code must be in the tool-only list or carry a
/// `# lint-allow: smriti/unused-dependency — <reason>` line above its key.
class UnusedDependencyRule extends LintRule {
  UnusedDependencyRule({Set<String> toolOnly = const <String>{}})
    : _toolOnly = <String>{..._baseToolOnly, ...toolOnly},
      super(
        id: 'smriti/unused-dependency',
        guide: architectureLintGuide,
        covers: const <String>[
          'smriti/unused-dependency',
          'is never imported',
          'unused dependency',
        ],
        crossFile: true,
      );

  final Set<String> _toolOnly;
  Map<String, String> _sources = const <String, String>{};
  Map<String, Set<String>>? _index;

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
    if (!reportsOn(path)) {
      return const <LintViolation>[];
    }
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
      ..._section(path, doc, lines, 'dependencies', _runtimeDirs),
      ..._section(path, doc, lines, 'dev_dependencies', _devDirs),
    ];
  }

  List<LintViolation> _section(
    String path,
    YamlMap doc,
    List<String> lines,
    String section,
    List<String> dirs,
  ) {
    final String dir = p.posix.dirname(path);
    final List<PubspecKey>? keys = pubspecSectionKeys(doc, lines, section);
    if (keys == null) {
      return const <LintViolation>[];
    }
    final String where = _sectionWhere[section]!;
    final List<LintViolation> out = <LintViolation>[];
    for (final PubspecKey key in keys) {
      if (_exempt(key.name, key.value) ||
          _allowedAt(lines, key.line) ||
          _imported(dir, key.name, dirs)) {
        continue;
      }
      out.add(
        violation(
          path,
          key.line + 1,
          'dependency "${key.name}" is never imported under $where; remove it',
        ),
      );
    }
    return out;
  }

  bool _allowedAt(List<String> lines, int i) =>
      i > 0 && _allowComment.hasMatch(lines[i - 1]);

  bool _exempt(String name, Object? value) =>
      (_sdkExempt.contains(name) && value is YamlMap && value['sdk'] != null) ||
      _toolOnly.contains(name) ||
      _toolSuffixes.any(name.endsWith);

  Set<String> _namesUnder(String prefix) {
    final Map<String, Set<String>> index = _index ??= <String, Set<String>>{};
    return index.putIfAbsent(prefix, () {
      final Set<String> names = <String>{};
      for (final MapEntry<String, String> e in _sources.entries) {
        if (e.key.endsWith('.dart') && e.key.startsWith(prefix)) {
          names.addAll(_packageNames(e.value));
        }
      }
      return names;
    });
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
    return dirs.any((String d) => _namesUnder('$dir/$d/').contains(name));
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
