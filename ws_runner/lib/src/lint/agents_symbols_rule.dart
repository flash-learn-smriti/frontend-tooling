import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/src/host/host_layout.dart';
import 'package:ws_runner/src/io/io_host_files.dart';
import 'package:ws_runner/src/lint/doc_blocks.dart';
import 'package:ws_runner/src/lint/lib_sources.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/word_scan.dart';
import 'package:ws_runner/src/workspace/host_files.dart';
import 'package:yaml/yaml.dart';

RegExp get _docPath => HostLayout.packagePattern(r'(?:AGENTS|README)\.md$');
final RegExp _memberPubspec = RegExp(r'^[^/]+/[^/]+/pubspec\.yaml$');
final RegExp _backticked = RegExp('`([^`]+)`');
final RegExp _identifier = RegExp(r'^_?[A-Za-z]\w*(?:\.[A-Za-z_]\w*)*$');
final RegExp _fileExtension = RegExp(
  r'\.(?:dart|yaml|yml|md|json|arb|sh|toml|proto|lock|js|drift)$',
);
final RegExp _lower = RegExp('[a-z]');
final RegExp _upper = RegExp('[A-Z]');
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
  AgentsSymbolsRule({this.files = const IoHostFiles()});

  final HostFiles files;
  Map<String, String> _sources = const <String, String>{};
  Map<String, Set<String>>? _depsIndex;
  final Map<String, Set<String>> _present = <String, Set<String>>{};
  final Map<String, Set<String>> _absent = <String, Set<String>>{};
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
    _present.clear();
    _absent.clear();
    _visibleDirs.clear();
    _depsIndex = null;
  }

  Map<String, Set<String>> get _deps => _depsIndex ??= _indexPackages(_sources);

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    final String dir = p.posix.dirname(path);
    final List<_Item> items = _scanLines(path, source);
    final Set<String> needed = <String>{
      for (final _Item item in items)
        if (item case _Ref(:final String token)) ...?_segmentsOf(token),
    };
    final Set<String> present = needed.isEmpty
        ? const <String>{}
        : _presence(dir, needed);
    return <LintViolation>[
      for (final _Item item in items)
        if (_violationOf(path, dir, item, present, files)
            case final LintViolation v)
          v,
    ];
  }

  List<_Item> _scanLines(String path, String source) {
    final List<_Item> items = <_Item>[];
    final DocBlocks blocks = DocBlocks();
    final List<String> lines = source.split('\n');
    for (int i = 0; i < lines.length; i++) {
      final String line = lines[i];
      switch (blocks.region(line.trim())) {
        case DocRegion.skipped:
          break;
        case DocRegion.generated:
          if (line.contains('TODO describe')) {
            items.add(
              _Todo(
                violation(
                  path,
                  i + 1,
                  'TODO describe left in a generated block: describe the file',
                ),
              ),
            );
          }
        case DocRegion.prose:
          for (final RegExpMatch m in _backticked.allMatches(line)) {
            items.add(_Ref(i + 1, m.group(1)!));
          }
      }
    }
    return items;
  }

  LintViolation? _violationOf(
    String path,
    String dir,
    _Item item,
    Set<String> present,
    HostFiles files,
  ) => switch (item) {
    _Todo(:final LintViolation violation) => violation,
    _Ref(:final int line, :final String token) =>
      token.startsWith('lib/')
          ? _checkPath(path, dir, line, token, files)
          : _checkIdentifier(path, dir, line, token, present),
  };

  List<String>? _segmentsOf(String token) {
    if (token.startsWith('lib/')) {
      return null;
    }
    final bool call = token.endsWith('()');
    final String name = call ? token.substring(0, token.length - 2) : token;
    if (!_identifier.hasMatch(name) || _fileExtension.hasMatch(name)) {
      return null;
    }
    final List<String> segments = name.split('.');
    if (!call && !segments.any(_isCamel)) {
      return null;
    }
    return segments;
  }

  Set<String> _presence(String dir, Set<String> needed) {
    final Set<String> present = _present.putIfAbsent(dir, () => <String>{});
    final Set<String> absent = _absent.putIfAbsent(dir, () => <String>{});
    final Set<String> unknown = <String>{
      for (final String w in needed)
        if (!present.contains(w) && !absent.contains(w)) w,
    };
    if (unknown.isNotEmpty) {
      final Set<String> found = findWords(_poolSources(dir), unknown);
      present.addAll(found);
      absent.addAll(unknown.difference(found));
    }
    return present;
  }

  Iterable<String> _poolSources(String dir) sync* {
    for (final String d in _visible(dir)) {
      for (final String key in _sources.keys) {
        if (key.startsWith('$d/') && _isPoolSource(key)) {
          yield _sources[key]!;
        }
      }
    }
  }

  LintViolation? _checkPath(
    String path,
    String dir,
    int line,
    String token,
    HostFiles files,
  ) {
    if (_pathSkip.hasMatch(token)) {
      return null;
    }
    final Set<String> visible = _visible(dir);
    for (final String alt in _expand(token)) {
      if (!visible.any((String d) => _exists(d, alt, files))) {
        return violation(
          path,
          line,
          '`$token` does not resolve in $dir, its dependencies or an app',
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
    Set<String> present,
  ) {
    final List<String>? segments = _segmentsOf(token);
    if (segments == null) {
      return null;
    }
    for (final String segment in segments) {
      if (!present.contains(segment)) {
        return violation(
          path,
          line,
          '`$token` is not declared in $dir, its dependencies or an app',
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

  bool _exists(String dir, String rel, HostFiles files) {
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
    return files.file(abs).existsSync() || files.directory(abs).existsSync();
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
    out.addAll(
      _deps.keys.where(
        (String d) => HostLayout.appRoots.any((String r) => d.startsWith(r)),
      ),
    );
    return out;
  });

  bool _isPoolSource(String path) =>
      path.endsWith('.dart') ||
      path.endsWith('.arb') ||
      p.posix.basename(path) == 'pubspec.yaml';

  Map<String, Set<String>> _indexPackages(Map<String, String> sources) {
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
    return <String, Set<String>>{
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

sealed class _Item {}

final class _Ref extends _Item {
  _Ref(this.line, this.token);

  final int line;
  final String token;
}

final class _Todo extends _Item {
  _Todo(this.violation);

  final LintViolation violation;
}
