import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/src/host/host_config.dart';
import 'package:ws_runner/src/host/host_layout.dart';
import 'package:ws_runner/src/lint/lib_sources.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/ui_config_shared_rule.dart';

RegExp get _source => HostLayout.memberSource;
const String _testMarker = 'visibleForTesting';

/// `smriti/ui-config-local`: a member of a package `*UiConfig` class is used
/// by two libraries of its package (a library counts with its parts) or by
/// another package's test, and by no other package's `lib/`; a public
/// top-level `@visibleForTesting` const in `lib/` is used by a test of its
/// package.
class UiConfigLocalRule extends LintRule {
  UiConfigLocalRule({UiConfigSettings? config})
    : _className = config?.className;

  final String? _className;
  Map<String, String> _sources = const <String, String>{};
  _Index? _index;

  @override
  String get id => 'smriti/ui-config-local';

  @override
  String get guide => 'docs/guides/design_system.md#Non-negotiables';

  @override
  List<String> get covers => const <String>[
    'smriti/ui-config-local',
    'package UiConfig member used by one library',
  ];

  @override
  bool get crossFile => true;

  @override
  bool get needsUnit => true;

  @override
  bool appliesTo(String path) =>
      _className != null && _source.hasMatch(path) && !isGeneratedDart(path);

  @override
  bool reportsOn(String path) => _source.firstMatch(path)?.group(3) == 'lib';

  @override
  bool mayReport(String path, String source) =>
      source.contains(_className!) || source.contains(_testMarker);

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
    if (unit == null || !reportsOn(path)) {
      return const <LintViolation>[];
    }
    final _Index index = _index ??= _Index.build(_sources, _className!);
    final String pkg = _source.firstMatch(path)!.group(1)!;
    return <LintViolation>[
      if (HostLayout.memberConfigDir.hasMatch(path))
        ..._memberViolations(path, unit, index, pkg),
      ..._testConstViolations(path, unit, index, pkg),
    ];
  }

  List<LintViolation> _memberViolations(
    String path,
    CompilationUnit unit,
    _Index index,
    String pkg,
  ) => <LintViolation>[
    for (final String cls in _packageClasses(unit, _className!))
      for (final (String name, int offset) in staticMembersOf(unit, cls))
        if (index.memberProblem(pkg, '$cls.$name') case final String message)
          violation(path, _lineOf(unit, offset), '$cls.$name $message'),
  ];

  List<LintViolation> _testConstViolations(
    String path,
    CompilationUnit unit,
    _Index index,
    String pkg,
  ) => <LintViolation>[
    for (final (String name, int offset) in _testConsts(unit))
      if (!index.testNames(pkg).contains(name))
        violation(
          path,
          _lineOf(unit, offset),
          '$name is @visibleForTesting, but no test of '
          '${p.posix.basename(pkg)} uses it: make it private',
        ),
  ];
}

int _lineOf(CompilationUnit unit, int offset) =>
    unit.lineInfo.getLocation(offset).lineNumber;

Iterable<String> _packageClasses(CompilationUnit unit, String core) => <String>[
  for (final CompilationUnitMember d in unit.declarations)
    if (d is ClassDeclaration &&
        _isPackageClass(d.namePart.typeName.lexeme, core))
      d.namePart.typeName.lexeme,
];

bool _isPackageClass(String name, String core) =>
    name.endsWith(core) && name != core;

List<(String, int)> _testConsts(CompilationUnit unit) => <(String, int)>[
  for (final TopLevelVariableDeclaration d
      in unit.declarations.whereType<TopLevelVariableDeclaration>())
    if (_isTestConst(d)) ..._publicNames(d.variables),
];

bool _isTestConst(TopLevelVariableDeclaration d) =>
    d.variables.isConst &&
    d.metadata.any((Annotation a) => a.name.name == _testMarker);

List<(String, int)> _publicNames(VariableDeclarationList list) =>
    <(String, int)>[
      for (final VariableDeclaration v in list.variables)
        if (!v.name.lexeme.startsWith('_')) (v.name.lexeme, v.name.offset),
    ];

class _Uses {
  final Set<String> libraries = <String>{};
  final Set<String> otherLibPackages = <String>{};
  bool otherPackageTest = false;
}

class _Index {
  _Index(this._sources, this._core);

  factory _Index.build(Map<String, String> sources, String core) {
    final _Index index = _Index(sources, core);
    for (final MapEntry<String, String>(key: String path, value: String source)
        in sources.entries) {
      if (source.contains(core)) {
        index._addReferences(path, source);
      }
    }
    return index;
  }

  final Map<String, String> _sources;
  final String _core;
  final Map<String, Map<String, _Uses>> _uses = <String, Map<String, _Uses>>{};
  final Map<String, Set<String>> _testNames = <String, Set<String>>{};

  void _addReferences(String path, String source) {
    final RegExpMatch m = _source.firstMatch(path)!;
    final String pkg = m.group(1)!;
    final bool isLib = m.group(3) == 'lib';
    final CompilationUnit unit = parseString(
      content: source,
      throwIfDiagnostics: false,
    ).unit;
    final _References refs = _References(_core);
    unit.accept(refs);
    if (refs.found.isEmpty) {
      return;
    }
    final String library = isLib ? _libraryOf(path, unit) : path;
    for (final (String cls, String member) in refs.found) {
      final String owner = _ownerOf(cls) ?? pkg;
      final _Uses uses = _uses
          .putIfAbsent(owner, () => <String, _Uses>{})
          .putIfAbsent('$cls.$member', _Uses.new);
      if (owner == pkg) {
        if (isLib) {
          uses.libraries.add(library);
        }
      } else if (isLib) {
        uses.otherLibPackages.add(p.posix.basename(pkg));
      } else {
        uses.otherPackageTest = true;
      }
    }
  }

  final Map<String, String?> _owners = <String, String?>{};

  String? _ownerOf(String cls) => _owners.putIfAbsent(cls, () {
    for (final MapEntry<String, String>(key: String path, value: String source)
        in _sources.entries) {
      if (HostLayout.memberConfigDir.hasMatch(path) &&
          source.contains('class $cls ')) {
        return _source.firstMatch(path)!.group(1);
      }
    }
    return null;
  });

  String? memberProblem(String pkg, String key) {
    final _Uses? uses = _uses[pkg]?[key];
    if (uses == null) {
      return 'is unused: delete it';
    }
    if (uses.otherLibPackages.isNotEmpty) {
      return "is used by ${uses.otherLibPackages.join(', ')}'s lib too: "
          'move it into the shared $_core';
    }
    if (uses.libraries.length >= 2 || uses.otherPackageTest) {
      return null;
    }
    if (uses.libraries.isEmpty) {
      return 'is unused: delete it';
    }
    return 'is used only by ${uses.libraries.single}: move it there as a '
        'private const, or a @visibleForTesting const when its tests use it';
  }

  Set<String> testNames(String pkg) => _testNames.putIfAbsent(pkg, () {
    final _Names names = _Names();
    for (final MapEntry<String, String>(key: String path, value: String source)
        in _sources.entries) {
      if (path.startsWith('$pkg/test/')) {
        parseString(
          content: source,
          throwIfDiagnostics: false,
        ).unit.accept(names);
      }
    }
    return names.found;
  });
}

String _libraryOf(String path, CompilationUnit unit) {
  for (final Directive d in unit.directives) {
    if (d is PartOfDirective) {
      final String? value = d.uri?.stringValue;
      if (value != null) {
        return p.posix.normalize(p.posix.join(p.posix.dirname(path), value));
      }
    }
  }
  return path;
}

class _References extends RecursiveAstVisitor<void> {
  _References(this.core);

  final String core;
  final Set<(String, String)> found = <(String, String)>{};

  @override
  void visitComment(Comment node) {}

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    final String cls = node.prefix.name;
    if (_isPackageClass(cls, core)) {
      found.add((cls, node.identifier.name));
    }
    super.visitPrefixedIdentifier(node);
  }
}

class _Names extends RecursiveAstVisitor<void> {
  final Set<String> found = <String>{};

  @override
  void visitComment(Comment node) {}

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    found.add(node.name);
    super.visitSimpleIdentifier(node);
  }
}
