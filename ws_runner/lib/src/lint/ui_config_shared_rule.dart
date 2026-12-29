import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:ws_runner/src/host/host_config.dart';
import 'package:ws_runner/src/host/host_layout.dart';
import 'package:ws_runner/src/lint/lib_sources.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';

final RegExp _scaleToken = RegExp('^(spacing|motion|fontWeight)[A-Z0-9]');

/// `smriti/ui-config-shared`: every member of the host's shared UI config class, other than a
/// scale token (`spacing*`, `motion*`, `fontWeight*`, `cornerRadius`), is used
/// by the `lib/` of at least two packages. Off without `lint.ui_config`.
class UiConfigSharedRule extends LintRule {
  // ignore: prefer_initializing_formals
  UiConfigSharedRule({UiConfigSettings? config}) : _config = config;

  final UiConfigSettings? _config;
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
      _config != null &&
      HostLayout.memberLib.hasMatch(path) &&
      !isGeneratedDart(path);

  @override
  bool reportsOn(String path) => path == _config?.file;

  @override
  void prepare(Map<String, String> sources) {
    _users = <String, Set<String>>{};
    final String? className = _config?.className;
    if (className == null) {
      return;
    }
    for (final MapEntry<String, String>(key: String path, value: String source)
        in sources.entries) {
      if (!source.contains(className)) {
        continue;
      }
      final String pkg = HostLayout.memberLib.firstMatch(path)!.group(2)!;
      for (final String member in uiConfigReferences(
        parseString(content: source, throwIfDiagnostics: false).unit,
        className,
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
    final String? className = _config?.className;
    if (className == null || path != _config?.file || unit == null) {
      return const <LintViolation>[];
    }
    final List<LintViolation> out = <LintViolation>[];
    for (final (String name, int offset) in staticMembersOf(unit, className)) {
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
              ? '$className.$name is unused: delete it'
              : '$className.$name is used only by ${users.single}: '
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
      for (final ClassDeclaration d
          in unit.declarations.whereType<ClassDeclaration>())
        if (d.namePart.typeName.lexeme == className) ..._staticFieldsOf(d),
    ];

List<(String, int)> _staticFieldsOf(ClassDeclaration d) => <(String, int)>[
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
