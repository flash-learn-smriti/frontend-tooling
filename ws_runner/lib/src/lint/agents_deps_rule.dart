import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/structure.dart';
import 'package:yaml/yaml.dart';

final RegExp _packageAgents = RegExp(r'^packages/[^/]+/AGENTS\.md$');
final RegExp _depsLine = RegExp(r'^\s*(?:[-*]\s*)?(?:\*\*)?Deps:?(?:\*\*)?:?');
final RegExp _backticked = RegExp('`([^`]+)`');

/// `smriti/agents-deps`: a package's `AGENTS.md` `Deps:` line lists exactly
/// the workspace packages its `pubspec.yaml` depends on.
///
/// ponytail: only `dependencies:` count, and only `packages/<x>/AGENTS.md`
/// files are checked.
class AgentsDepsRule extends LintRule {
  Map<String, String> _sources = const <String, String>{};
  Set<String> _members = const <String>{};

  @override
  String get id => 'smriti/agents-deps';

  @override
  String get guide => architectureLintGuide;
  @override
  List<String> get covers => const <String>['smriti/agents-deps', 'Deps: line'];

  @override
  bool get crossFile => true;

  @override
  bool appliesTo(String path) =>
      _packageAgents.hasMatch(path) ||
      (p.posix.basename(path) == 'pubspec.yaml' && memberDir(path) != null);

  @override
  bool reportsOn(String path) => _packageAgents.hasMatch(path);

  @override
  void prepare(Map<String, String> sources) {
    _sources = sources;
    _members = <String>{
      for (final MapEntry<String, String> e in sources.entries)
        if (p.posix.basename(e.key) == 'pubspec.yaml') ...?_nameOf(e.value),
    };
  }

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!_packageAgents.hasMatch(path)) {
      return const <LintViolation>[];
    }
    final String? pubspec = _sources['${p.posix.dirname(path)}/pubspec.yaml'];
    if (pubspec == null) {
      return const <LintViolation>[];
    }
    final Set<String> deps = _workspaceDeps(pubspec);
    final List<String> lines = source.split('\n');
    final int at = lines.indexWhere(_depsLine.hasMatch);
    if (at < 0) {
      if (deps.isEmpty) {
        return const <LintViolation>[];
      }
      final List<String> sorted = deps.toList()..sort();
      return <LintViolation>[
        violation(path, 1, 'add a Deps: line listing ${sorted.join(', ')}'),
      ];
    }
    final Set<String> listed = <String>{
      for (final RegExpMatch m in _backticked.allMatches(lines[at]))
        if (_members.contains(m.group(1))) m.group(1)!,
    };
    return <LintViolation>[
      for (final String name in (listed.difference(deps).toList()..sort()))
        violation(
          path,
          at + 1,
          'Deps: lists $name which is not a dependency in pubspec.yaml',
        ),
      for (final String name in (deps.difference(listed).toList()..sort()))
        violation(path, at + 1, 'Deps: is missing $name from pubspec.yaml'),
    ];
  }

  Set<String> _workspaceDeps(String pubspec) {
    final YamlMap? doc = _load(pubspec);
    final Object? deps = doc?['dependencies'];
    return deps is YamlMap
        ? <String>{
            for (final Object? k in deps.keys)
              if (_members.contains('$k')) '$k',
          }
        : <String>{};
  }

  Iterable<String>? _nameOf(String pubspec) {
    final Object? name = _load(pubspec)?['name'];
    return name is String ? <String>[name] : null;
  }

  YamlMap? _load(String source) {
    try {
      final Object? doc = loadYaml(source);
      return doc is YamlMap ? doc : null;
    } on YamlException {
      return null;
    }
  }
}
