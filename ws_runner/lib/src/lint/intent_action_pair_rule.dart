import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/structure.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

final RegExp _interactions = RegExp('/lib/(.+/)?interactions/');

typedef _Decl = ({String path, int line, String name});

/// `smriti/intent-action-pair`: every public concrete `…Intent` under an
/// app's or a package's `lib/` is bound by an `Action` somewhere in the
/// workspace (its type argument names the intent, so a shadowing action in
/// another package counts), and every public `Action` subclass is named
/// `…Action` and lives under an `interactions/` directory.
class IntentActionPairRule extends StructureRule {
  Map<String, List<LintViolation>> _byPath =
      const <String, List<LintViolation>>{};

  @override
  String get id => 'smriti/intent-action-pair';

  @override
  String get guide => 'docs/guides/interactions.md#Writing one';

  @override
  List<String> get covers => const <String>[
    'smriti/intent-action-pair',
    'no Action binds',
  ];

  @override
  bool get crossFile => true;

  @override
  bool appliesTo(String path) => isAppLibSource(path);

  @override
  bool mayReport(String path, String source) =>
      source.contains('Intent') || source.contains('Action');

  @override
  void prepare(Map<String, String> sources) {
    final Map<String, _Decl> intents = <String, _Decl>{};
    final Set<String> bound = <String>{};
    _byPath = <String, List<LintViolation>>{};
    void add(String path, int line, String message) =>
        (_byPath[path] ??= <LintViolation>[]).add(
          violation(path, line, message),
        );

    for (final MapEntry<String, String> e in sources.entries) {
      if (!e.value.contains('Intent') && !e.value.contains('Action')) {
        continue;
      }
      final CompilationUnit unit = parseDart(e.key, e.value);
      for (final ClassDeclaration c
          in unit.declarations.whereType<ClassDeclaration>()) {
        final String name = c.namePart.typeName.lexeme;
        final NamedType? parent = c.extendsClause?.superclass;
        if (parent == null) {
          continue;
        }
        final String parentName = parent.name.lexeme;
        if (parentName.endsWith('Action')) {
          for (final TypeAnnotation t
              in parent.typeArguments?.arguments ?? const <TypeAnnotation>[]) {
            if (t is NamedType) {
              bound.add(t.name.lexeme);
            }
          }
          if (name.startsWith('_')) {
            continue;
          }
          if (!name.endsWith('Action')) {
            add(
              e.key,
              lineOf(unit, c),
              '$name is an Action; name it `…Action`',
            );
          }
          if (!_interactions.hasMatch(e.key)) {
            add(
              e.key,
              lineOf(unit, c),
              '$name is an Action; move it under an `interactions/` directory',
            );
          }
        } else if (parentName.endsWith('Intent') &&
            name.endsWith('Intent') &&
            !name.startsWith('_') &&
            c.abstractKeyword == null &&
            c.sealedKeyword == null) {
          intents[name] = (path: e.key, line: lineOf(unit, c), name: name);
        }
      }
    }
    for (final _Decl d in intents.values) {
      if (!bound.contains(d.name)) {
        add(
          d.path,
          d.line,
          'no Action binds ${d.name}; write its `${_stem(d.name)}Action` '
          'beside it, or delete the intent',
        );
      }
    }
  }

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) => _byPath[path] ?? const <LintViolation>[];
}

String _stem(String intent) =>
    intent.substring(0, intent.length - 'Intent'.length);
