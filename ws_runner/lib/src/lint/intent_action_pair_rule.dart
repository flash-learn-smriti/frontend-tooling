import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/structure.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

// quality-ignore: cohesion — appliesTo matches app paths and mayReport looks for the words Intent and Action, without touching the workspace sources

final RegExp _interactions = RegExp('/lib/(.+/)?interactions/');

const String _gap = r'(?:\s|//[^\n]*|/\*[\s\S]*?\*/)';
final RegExp _extendsIntentOrAction = RegExp(
  'extends$_gap+(?:[\\w\$]+$_gap*\\.$_gap*)?[\\w\$]*(?:Action|Intent)(?![\\w\$])',
);

typedef _Decl = ({String path, int line, String name});

/// `smriti/intent-action-pair`: every public concrete `…Intent` under an
/// app's or a package's `lib/` is bound by an `Action` somewhere in the
/// workspace (its type argument names the intent, so a shadowing action in
/// another package counts), and every public `Action` subclass is named
/// `…Action` and lives under an `interactions/` directory.
class IntentActionPairRule extends StructureRule {
  IntentActionPairRule()
    : super(
        id: 'smriti/intent-action-pair',
        guide: 'docs/guides/interactions.md#Writing one',
        covers: const <String>['smriti/intent-action-pair', 'no Action binds'],
        crossFile: true,
      );

  Map<String, String> _sources = const <String, String>{};
  _Global? _global;
  bool _narrowed = false;

  @override
  bool appliesTo(String path) => isAppLibSource(path);

  @override
  bool mayReport(String path, String source) =>
      source.contains('Intent') || source.contains('Action');

  @override
  void prepare(Map<String, String> sources) {
    _sources = sources;
    _global = null;
    _narrowed = false;
  }

  _Global _globalFor(_Facts own) {
    final _Global? cached = _global;
    if (cached != null) {
      return cached;
    }
    if (_narrowed) {
      return _global = _indexWorkspace(_sources);
    }
    _narrowed = true;
    final RegExp names = RegExp(
      <String>[for (final _Decl d in own.intents) RegExp.escape(d.name)]
          .join('|'),
    );
    return _indexWorkspace(_sources, names);
  }

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    final String? own = _sources[path];
    if (own == null) {
      return const <LintViolation>[];
    }
    final List<LintViolation> out = <LintViolation>[];
    final _Facts facts = _facts(path, own);
    for (final (int, String) a in facts.actionIssues) {
      out.add(violation(path, a.$1, a.$2));
    }
    if (facts.intents.isNotEmpty) {
      final _Global global = _globalFor(facts);
      for (final _Decl d in global.intents.values) {
        if (d.path == path && !global.bound.contains(d.name)) {
          out.add(
            violation(
              path,
              d.line,
              'no Action binds ${d.name}; write its `${_stem(d.name)}Action` '
              'beside it, or delete the intent',
            ),
          );
        }
      }
    }
    return out;
  }
}

typedef _Facts = ({
  List<(int, String)> actionIssues,
  List<String> bound,
  List<_Decl> intents,
});

typedef _Global = ({Map<String, _Decl> intents, Set<String> bound});

_Global _indexWorkspace(Map<String, String> sources, [RegExp? mentions]) {
  final Map<String, _Decl> intents = <String, _Decl>{};
  final Set<String> bound = <String>{};
  for (final MapEntry<String, String> e in sources.entries) {
    if (mentions != null && !mentions.hasMatch(e.value)) {
      continue;
    }
    if (!_extendsIntentOrAction.hasMatch(e.value)) {
      continue;
    }
    final _Facts facts = _facts(e.key, e.value);
    bound.addAll(facts.bound);
    for (final _Decl d in facts.intents) {
      intents[d.name] = d;
    }
  }
  return (intents: intents, bound: bound);
}

_Facts _facts(String path, String source) {
  if (!_extendsIntentOrAction.hasMatch(source)) {
    return (
      actionIssues: <(int, String)>[],
      bound: <String>[],
      intents: <_Decl>[],
    );
  }
  final CompilationUnit unit = parseDart(path, source);
  final _FactsBuilder builder = _FactsBuilder(path, unit);
  for (final ClassDeclaration c
      in unit.declarations.whereType<ClassDeclaration>()) {
    builder.addClass(c);
  }
  return (
    actionIssues: builder.actionIssues,
    bound: builder.bound,
    intents: builder.intents,
  );
}

class _FactsBuilder {
  _FactsBuilder(this._path, this._unit);

  final String _path;
  final CompilationUnit _unit;
  final List<(int, String)> actionIssues = <(int, String)>[];
  final List<String> bound = <String>[];
  final List<_Decl> intents = <_Decl>[];

  void addClass(ClassDeclaration c) {
    final NamedType? parent = c.extendsClause?.superclass;
    if (parent == null) {
      return;
    }
    final String parentName = parent.name.lexeme;
    if (parentName.endsWith('Action')) {
      _addAction(c, parent);
    } else if (_isConcreteIntent(c, parentName)) {
      intents.add((
        path: _path,
        line: lineOf(_unit, c),
        name: c.namePart.typeName.lexeme,
      ));
    }
  }

  void _addAction(ClassDeclaration c, NamedType parent) {
    for (final TypeAnnotation t
        in parent.typeArguments?.arguments ?? const <TypeAnnotation>[]) {
      if (t is NamedType) {
        bound.add(t.name.lexeme);
      }
    }
    final String name = c.namePart.typeName.lexeme;
    if (name.startsWith('_')) {
      return;
    }
    if (!name.endsWith('Action')) {
      actionIssues.add((
        lineOf(_unit, c),
        '$name is an Action; name it `…Action`',
      ));
    }
    if (!_interactions.hasMatch(_path)) {
      actionIssues.add((
        lineOf(_unit, c),
        '$name is an Action; move it under an `interactions/` directory',
      ));
    }
  }

  bool _isConcreteIntent(ClassDeclaration c, String parentName) {
    final String name = c.namePart.typeName.lexeme;
    final bool intentShaped =
        parentName.endsWith('Intent') && name.endsWith('Intent');
    final bool concrete = c.abstractKeyword == null && c.sealedKeyword == null;
    return intentShaped && !name.startsWith('_') && concrete;
  }
}

String _stem(String intent) =>
    intent.substring(0, intent.length - 'Intent'.length);
