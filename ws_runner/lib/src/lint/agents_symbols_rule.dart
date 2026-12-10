import 'dart:io';

import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/src/lint/lib_sources.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:yaml/yaml.dart';

final RegExp _docPath = RegExp(r'^packages/[^/]+/(?:AGENTS|README)\.md$');
final RegExp _memberPubspec = RegExp(r'^[^/]+/[^/]+/pubspec\.yaml$');
final RegExp _backticked = RegExp('`([^`]+)`');
final RegExp _generatedOpen = RegExp(r'^<!-- generated:[a-z]+ -->$');
const String _generatedClose = '<!-- /generated -->';
final RegExp _identifier = RegExp(r'^_?[A-Za-z]\w*(?:\.[A-Za-z_]\w*)*$');
final RegExp _fileExtension = RegExp(
  r'\.(?:dart|yaml|yml|md|json|arb|sh|toml|proto|lock|js|drift)$',
);
final RegExp _lower = RegExp('[a-z]');
final RegExp _upper = RegExp('[A-Z]');
final RegExp _word = RegExp(r'[A-Za-z_]\w*');
final RegExp _pathSkip = RegExp(r'[*<>…\s]');
final RegExp _braceGroup = RegExp(r'\{([^{}]*)\}');

/// `smriti/agents-symbols`: backticked identifiers and `lib/` paths in a
/// package's `AGENTS.md` or `README.md`, outside generated blocks, must
/// resolve in that package, its workspace dependencies or `apps/*`. A
/// `TODO describe` left in a generated block is a violation too.
///
/// ponytail: a name matches textually, any word in a non-comment line of a
/// visible `.dart`, `.arb` or `pubspec.yaml`; declarations are not resolved,
/// and strings, block comments and `apps/*` all count as visible.
class AgentsSymbolsRule extends LintRule {
  Map<String, String> _sources = const <String, String>{};
  Map<String, Set<String>> _deps = const <String, Set<String>>{};
  final Map<String, Set<String>> _words = <String, Set<String>>{};
  final Map<String, Set<String>> _pools = <String, Set<String>>{};
  final Map<String, Set<String>> _visibleDirs = <String, Set<String>>{};
  String? _root;

  @override
  String get id => 'smriti/agents-symbols';

  @override
  String get guide => 'docs/guides/code_style.md#Custom lint rules';

  @override
  List<String> get covers => const <String>[
    'smriti/agents-symbols',
    'Package AGENTS.md went stale',
    'Package docs went stale',
  ];

  @override
  bool get crossFile => true;

  @override
  bool appliesTo(String path) =>
      reportsOn(path) ||
      isDartSource(path) ||
      path.endsWith('.arb') ||
      p.posix.basename(path) == 'pubspec.yaml';

  @override
  bool reportsOn(String path) => _docPath.hasMatch(path);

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
    _words.clear();
    _pools.clear();
    _visibleDirs.clear();
    _indexPackages(sources);
  }

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    final String dir = p.posix.dirname(path);
    final List<LintViolation> out = <LintViolation>[];
    bool fenced = false;
    bool generated = false;
    final List<String> lines = source.split('\n');
    for (int i = 0; i < lines.length; i++) {
      final String line = lines[i];
      final String trimmed = line.trim();
      if (trimmed.startsWith('```') || trimmed.startsWith('~~~')) {
        fenced = !fenced;
      } else if (fenced) {
        continue;
      } else if (_generatedOpen.hasMatch(trimmed)) {
        generated = true;
      } else if (trimmed == _generatedClose) {
        generated = false;
      } else if (generated) {
        if (line.contains('TODO describe')) {
          out.add(
            violation(
              path,
              i + 1,
              'TODO describe left in a generated block: describe the file',
            ),
          );
        }
      } else {
        for (final RegExpMatch m in _backticked.allMatches(line)) {
          final LintViolation? v = _checkToken(path, dir, i + 1, m.group(1)!);
          if (v != null) {
            out.add(v);
          }
        }
      }
    }
    return out;
  }

  LintViolation? _checkToken(String path, String dir, int line, String token) {
    if (token.startsWith('lib/')) {
      return _checkPath(path, dir, line, token);
    }
    return _checkIdentifier(path, dir, line, token);
  }

  LintViolation? _checkPath(String path, String dir, int line, String token) {
    if (_pathSkip.hasMatch(token)) {
      return null;
    }
    final Set<String> visible = _visible(dir);
    for (final String alt in _expand(token)) {
      if (!visible.any((String d) => _exists(d, alt))) {
        return violation(
          path,
          line,
          '`$token` does not resolve in $dir, its dependencies or apps/',
        );
      }
    }
    return null;
  }

  LintViolation? _checkIdentifier(
    String path,
    String dir,
    int line,
    String token,
  ) {
    final bool call = token.endsWith('()');
    final String name = call ? token.substring(0, token.length - 2) : token;
    if (!_identifier.hasMatch(name) || _fileExtension.hasMatch(name)) {
      return null;
    }
    final List<String> segments = name.split('.');
    if (!call && !segments.any(_isCamel)) {
      return null;
    }
    final Set<String> pool = _pool(dir);
    for (final String segment in segments) {
      if (!pool.contains(segment)) {
        return violation(
          path,
          line,
          '`$token` is not declared in $dir, its dependencies or apps/',
        );
      }
    }
    return null;
  }

  bool _isCamel(String segment) =>
      _lower.hasMatch(segment) && _upper.hasMatch(segment);

  List<String> _expand(String token) {
    final RegExpMatch? m = _braceGroup.firstMatch(token);
    if (m == null) {
      return <String>[token];
    }
    return <String>[
      for (final String alt in m.group(1)!.split(','))
        token.replaceRange(m.start, m.end, alt),
    ];
  }

  bool _exists(String dir, String rel) {
    final String base = '$dir/$rel';
    final String trimmed = base.endsWith('/')
        ? base.substring(0, base.length - 1)
        : base;
    if (_sources.keys.any(
      (String k) => k == trimmed || k.startsWith('$trimmed/'),
    )) {
      return true;
    }
    final String? root = _root;
    if (root == null) {
      return false;
    }
    final String abs = p.join(root, trimmed);
    return File(abs).existsSync() || Directory(abs).existsSync();
  }

  Set<String> _visible(String dir) => _visibleDirs.putIfAbsent(dir, () {
    final Set<String> out = <String>{};
    final List<String> queue = <String>[dir];
    while (queue.isNotEmpty) {
      final String d = queue.removeLast();
      if (out.add(d)) {
        queue.addAll(_deps[d] ?? const <String>{});
      }
    }
    out.addAll(_deps.keys.where((String d) => d.startsWith('apps/')));
    return out;
  });

  Set<String> _pool(String dir) => _pools.putIfAbsent(dir, () {
    final Set<String> out = <String>{};
    for (final String d in _visible(dir)) {
      for (final String key in _sources.keys) {
        if (key.startsWith('$d/') && _isPoolSource(key)) {
          out.addAll(_wordsOf(key));
        }
      }
    }
    return out;
  });

  Set<String> _wordsOf(String path) => _words.putIfAbsent(path, () {
    final Set<String> out = <String>{};
    for (final String line in _sources[path]!.split('\n')) {
      if (line.trimLeft().startsWith('//')) {
        continue;
      }
      for (final RegExpMatch m in _word.allMatches(line)) {
        out.add(m.group(0)!);
      }
    }
    return out;
  });

  bool _isPoolSource(String path) =>
      path.endsWith('.dart') ||
      path.endsWith('.arb') ||
      p.posix.basename(path) == 'pubspec.yaml';

  void _indexPackages(Map<String, String> sources) {
    final Map<String, String> dirByName = <String, String>{};
    final Map<String, Set<String>> declared = <String, Set<String>>{};
    for (final MapEntry<String, String> e in sources.entries) {
      if (!_memberPubspec.hasMatch(e.key)) {
        continue;
      }
      final String dir = p.posix.dirname(e.key);
      final YamlMap? doc = _load(e.value);
      final Object? name = doc?['name'];
      if (name is String) {
        dirByName[name] = dir;
      }
      declared[dir] = <String>{
        ..._keysOf(doc?['dependencies']),
        ..._keysOf(doc?['dev_dependencies']),
      };
    }
    _deps = <String, Set<String>>{
      for (final MapEntry<String, Set<String>> e in declared.entries)
        e.key: <String>{
          for (final String n in e.value)
            if (dirByName.containsKey(n)) dirByName[n]!,
        },
    };
  }

  Iterable<String> _keysOf(Object? map) =>
      map is YamlMap ? map.keys.map((Object? k) => '$k') : const <String>[];

  YamlMap? _load(String source) {
    try {
      final Object? doc = loadYaml(source);
      return doc is YamlMap ? doc : null;
    } on YamlException {
      return null;
    }
  }
}
