import 'package:analyzer/dart/ast/ast.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

const Set<String> _numericTypes = <String>{'double', 'int'};
final RegExp _tokenDecl = RegExp(
  r'static const double (spacing[A-Z0-9]\w*) = ([0-9]+(?:\.[0-9]+)?);',
);
final RegExp _nameWords = RegExp(
  'gap|padding|inset|spacing|margin',
  caseSensitive: false,
);

/// `smriti/spacing-token`: a private spacing const in UI code that repeats a
/// `UiConfig.spacing*` value. Off without the config's the UI config source.
class SpacingTokenRule extends UiLintRule {
  SpacingTokenRule({String? uiConfigSource, String className = 'the UI config'})
    : _configSource = uiConfigSource,
      _tokenClass = className;

  final String? _configSource;
  final String _tokenClass;
  Map<double, String>? _scale;

  @override
  String get id => 'smriti/spacing-token';

  @override
  List<String> get covers => const <String>[
    'smriti/spacing-token',
    'duplicates UiConfig',
  ];

  @override
  bool mayReport(String path, String source) =>
      source.contains('const') && _nameWords.hasMatch(source);

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!mayReport(path, source)) {
      return const <LintViolation>[];
    }
    final Map<double, String> scale = _scale ??= _scaleOf(_configSource);
    if (scale.isEmpty) {
      return const <LintViolation>[];
    }
    final CompilationUnit u = unit!;
    return <LintViolation>[
      for (final VariableDeclaration v in _candidates(u))
        if (_duplicateToken(v, scale) case final String token)
          _duplicate(path, u, v, token),
    ];
  }

  LintViolation _duplicate(
    String path,
    CompilationUnit unit,
    VariableDeclaration v,
    String token,
  ) => at(
    path,
    unit,
    v,
    '${v.name.lexeme} = ${v.initializer!.toSource()} duplicates '
    '$_tokenClass.$token; use the token',
  );
}

Iterable<VariableDeclaration> _candidates(CompilationUnit unit) sync* {
  for (final VariableDeclarationList list in _constLists(unit)) {
    final TypeAnnotation? type = list.type;
    if (type != null && !_isNumericType(type)) {
      continue;
    }
    for (final VariableDeclaration v in list.variables) {
      if (_isPrivateSpacingName(v.name.lexeme)) {
        yield v;
      }
    }
  }
}

bool _isPrivateSpacingName(String name) =>
    name.startsWith('_') && _nameWords.hasMatch(name);

String? _duplicateToken(VariableDeclaration v, Map<double, String> scale) {
  final double? value = _literalValue(v.initializer);
  return value == null ? null : scale[value];
}

Iterable<VariableDeclarationList> _constLists(CompilationUnit unit) sync* {
  for (final CompilationUnitMember d in unit.declarations) {
    if (d is TopLevelVariableDeclaration && d.variables.isConst) {
      yield d.variables;
    } else if (d is ClassDeclaration) {
      yield* _staticConstLists(d);
    }
  }
}

Iterable<VariableDeclarationList> _staticConstLists(
  ClassDeclaration decl,
) sync* {
  for (final ClassMember m in decl.body.members) {
    if (m is FieldDeclaration && m.isStatic && m.fields.isConst) {
      yield m.fields;
    }
  }
}

bool _isNumericType(TypeAnnotation type) =>
    type is NamedType && _numericTypes.contains(type.name.lexeme);

double? _literalValue(Expression? init) => switch (init) {
  IntegerLiteral(:final int? value) => value?.toDouble(),
  DoubleLiteral(:final double value) => value,
  _ => null,
};

Map<double, String> _scaleOf(String? source) {
  if (source == null) {
    return const <double, String>{};
  }
  final Map<double, String> scale = <double, String>{};
  for (final RegExpMatch m in _tokenDecl.allMatches(source)) {
    scale.putIfAbsent(double.parse(m.group(2)!), () => m.group(1)!);
  }
  return scale;
}
