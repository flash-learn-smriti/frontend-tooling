import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:ws_runner/src/lint/lib_sources.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';

const String _configPath = 'packages/core/lib/src/config/ui_config.dart';
const String _className = 'UiConfig';
final RegExp _libSource = RegExp(r'^((?:apps|packages)/([^/]+))/lib/.+\.dart$');
final RegExp _scaleToken = RegExp('^(spacing|motion|fontWeight)[A-Z0-9]');

/// `smriti/ui-config-shared`: every member of core's `UiConfig`, other than a
/// scale token (`spacing*`, `motion*`, `fontWeight*`, `cornerRadius`), is used
/// by the `lib/` of at least two packages.
class UiConfigSharedRule extends LintRule {
  Map<String, Set<String>> _users = <String, Set<String>>{};

  @override
  String get id => 'smriti/ui-config-shared';

  @override
  String get guide => 'docs/guides/design_system.md#Non-negotiables';

  @override
  List<String> get covers => const <String>[
    'smriti/ui-config-shared',
    'UiConfig member used by one package',
  ];

  @override
  bool get crossFile => true;

  @override
  bool get needsUnit => true;

  @override
  bool appliesTo(String path) =>
      _libSource.hasMatch(path) && !isGeneratedDart(path);

  @override
  bool reportsOn(String path) => path == _configPath;

  @override
  void prepare(Map<String, String> sources) {
    _users = <String, Set<String>>{};
    for (final MapEntry<String, String>(key: String path, value: String source)
        in sources.entries) {
      if (!source.contains(_className)) {
        continue;
      }
      final String pkg = _libSource.firstMatch(path)!.group(2)!;
      for (final String member in uiConfigReferences(
        parseString(content: source, throwIfDiagnostics: false).unit,
        _className,
      )) {
        _users.putIfAbsent(member, () => <String>{}).add(pkg);
      }
    }
  }

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (path != _configPath || unit == null) {
      return const <LintViolation>[];
    }
    final List<LintViolation> out = <LintViolation>[];
    for (final (String name, int offset) in staticMembersOf(unit, _className)) {
      if (name == 'cornerRadius' || _scaleToken.hasMatch(name)) {
        continue;
      }
      final Set<String> users = _users[name] ?? const <String>{};
      if (users.length >= 2) {
        continue;
      }
      out.add(
        violation(
          path,
          unit.lineInfo.getLocation(offset).lineNumber,
          users.isEmpty
              ? '$_className.$name is unused: delete it'
              : '$_className.$name is used only by ${users.single}: '
                    'move it into that package',
        ),
      );
    }
    return out;
  }
}

/// The member names `<className>.<member>` references in [unit], comments
/// excluded.
Set<String> uiConfigReferences(CompilationUnit unit, String className) {
  final _References visitor = _References(className);
  unit.accept(visitor);
  return visitor.members;
}

/// Each static field of the class [className] in [unit], with the offset of
/// its name.
List<(String, int)> staticMembersOf(CompilationUnit unit, String className) =>
    <(String, int)>[
      for (final CompilationUnitMember d in unit.declarations)
        if (d is ClassDeclaration && d.namePart.typeName.lexeme == className)
          for (final ClassMember m in d.body.members)
            if (m is FieldDeclaration && m.isStatic)
              for (final VariableDeclaration v in m.fields.variables)
                (v.name.lexeme, v.name.offset),
    ];

class _References extends RecursiveAstVisitor<void> {
  _References(this.className);

  final String className;
  final Set<String> members = <String>{};

  @override
  void visitComment(Comment node) {}

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    if (node.prefix.name == className) {
      members.add(node.identifier.name);
    }
    super.visitPrefixedIdentifier(node);
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    final Expression? target = node.target;
    if (target is PrefixedIdentifier && target.identifier.name == className) {
      members.add(node.propertyName.name);
    }
    super.visitPropertyAccess(node);
  }
}
