import 'dart:io';

import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

const String _configPath = 'packages/core/lib/src/config/ui_config.dart';
const Set<String> _numericTypes = <String>{'double', 'int'};
final RegExp _tokenDecl = RegExp(
  r'static const double (spacing[A-Z0-9]\w*) = ([0-9]+(?:\.[0-9]+)?);',
);
final RegExp _nameWords = RegExp(
  'gap|padding|inset|spacing|margin',
  caseSensitive: false,
);

Map<double, String>? _realScale;

/// `smriti/spacing-token`: a private spacing const in UI code that repeats a
/// `UiConfig.spacing*` value.
class SpacingTokenRule extends UiLintRule {
  SpacingTokenRule({String? uiConfigSource}) : _configSource = uiConfigSource;

  final String? _configSource;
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
    final Map<double, String> scale = _scale ??= _configSource == null
        ? _realScale ??= _scaleOf(_readRealConfig())
        : _scaleOf(_configSource);
    if (scale.isEmpty) {
      return const <LintViolation>[];
    }
    final List<LintViolation> out = <LintViolation>[];
    for (final VariableDeclarationList list in _constLists(unit!)) {
      if (list.type != null && !_isNumericType(list.type!)) {
        continue;
      }
      for (final VariableDeclaration v in list.variables) {
        final String name = v.name.lexeme;
        final Expression? init = v.initializer;
        if (!name.startsWith('_') || !_nameWords.hasMatch(name)) {
          continue;
        }
        final double? value = _literalValue(init);
        final String? token = value == null ? null : scale[value];
        if (token != null) {
          out.add(
            at(
              path,
              unit,
              v,
              '$name = ${init!.toSource()} duplicates UiConfig.$token; use '
              'the token',
            ),
          );
        }
      }
    }
    return out;
  }
}

Iterable<VariableDeclarationList> _constLists(CompilationUnit unit) sync* {
  for (final CompilationUnitMember d in unit.declarations) {
    if (d is TopLevelVariableDeclaration && d.variables.isConst) {
      yield d.variables;
    } else if (d is ClassDeclaration) {
      for (final ClassMember m in d.body.members) {
        if (m is FieldDeclaration && m.isStatic && m.fields.isConst) {
          yield m.fields;
        }
      }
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

String? _readRealConfig() {
  for (Directory dir = Directory.current.absolute; ; dir = dir.parent) {
    final File file = File(p.join(dir.path, _configPath));
    if (file.existsSync()) {
      return file.readAsStringSync();
    }
    if (dir.parent.path == dir.path) {
      return null;
    }
  }
}
