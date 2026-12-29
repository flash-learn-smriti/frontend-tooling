import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/structure.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

/// The handler names `on<E>` may register in a bloc named [bloc]: `_on`
/// plus [event], with or without its `Event` suffix, or a trailing run of
/// its words (`_onInsert`, `_onFormInsert` for `DeckFormInsertEvent`).
/// The first is the canonical one: the bloc's name prefix dropped.
List<String> handlerNames(String bloc, String event) {
  final String prefix = bloc.endsWith('Bloc')
      ? bloc.substring(0, bloc.length - 'Bloc'.length)
      : bloc;
  final String bare = event.endsWith('Event') && event.length > 'Event'.length
      ? event.substring(0, event.length - 'Event'.length)
      : event;
  final String canonical =
      prefix.isNotEmpty &&
          bare.startsWith(prefix) &&
          bare.length > prefix.length
      ? bare.substring(prefix.length)
      : bare;
  final List<String> out = <String>['_on$canonical', '_on$event'];
  for (int i = 0; i < bare.length; i++) {
    if (bare.codeUnitAt(i) >= 0x41 && bare.codeUnitAt(i) <= 0x5A) {
      out.add('_on${bare.substring(i)}');
    }
  }
  return out;
}

/// `smriti/bloc-handlers`: every `on<E>(…)` in a bloc constructor registers
/// a method named `_on<E>`, without the `Event` suffix and the bloc's
/// prefix as `DeckFormBloc` does (`on<DeckFormInsertEvent>(_onInsert)`).
class BlocHandlersRule extends StructureRule {
  @override
  String get id => 'smriti/bloc-handlers';

  @override
  String get guide => stateLintGuide;

  @override
  List<String> get covers => const <String>[
    'smriti/bloc-handlers',
    'registers an inline handler',
  ];

  @override
  bool get needsUnit => true;

  @override
  bool appliesTo(String path) => isAppLibSource(path);

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('on<')) {
      return const <LintViolation>[];
    }
    final List<LintViolation> out = <LintViolation>[];
    for (final ClassDeclaration c
        in unit!.declarations.whereType<ClassDeclaration>()) {
      if (!isBlocClass(c)) {
        continue;
      }
      final String bloc = c.namePart.typeName.lexeme;
      for (final ConstructorDeclaration k
          in c.body.members.whereType<ConstructorDeclaration>()) {
        out.addAll(_constructorViolations(path, unit, bloc, k));
      }
    }
    return out;
  }

  List<LintViolation> _constructorViolations(
    String path,
    CompilationUnit unit,
    String bloc,
    ConstructorDeclaration k,
  ) {
    final _Ons v = _Ons();
    k.body.accept(v);
    final List<LintViolation> out = <LintViolation>[];
    for (final MethodInvocation on in v.found) {
      final String? message = _registrationMessage(bloc, on);
      if (message != null) {
        out.add(at(path, unit, on, message));
      }
    }
    return out;
  }

  String? _registrationMessage(String bloc, MethodInvocation on) {
    final TypeAnnotation event = on.typeArguments!.arguments.single;
    final String e = event is NamedType ? event.name.lexeme : '$event';
    final List<String> allowed = handlerNames(bloc, e);
    final Expression? handler = positionalOf(on.argumentList).firstOrNull;
    final String? got = _handlerName(handler);
    if (got != null && allowed.contains(got)) {
      return null;
    }
    final String want = allowed.first;
    if (got == null) {
      return 'on<$e> registers an inline handler; register a method `$want`';
    }
    return 'on<$e> registers `$got`; name it `$want`';
  }
}

String? _handlerName(Expression? handler) {
  if (handler is SimpleIdentifier) {
    return handler.name;
  }
  if (handler is PropertyAccess && handler.target is ThisExpression) {
    return handler.propertyName.name;
  }
  return null;
}

class _Ons extends RecursiveAstVisitor<void> {
  final List<MethodInvocation> found = <MethodInvocation>[];

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.target == null &&
        node.methodName.name == 'on' &&
        node.typeArguments?.arguments.length == 1) {
      found.add(node);
    }
    super.visitMethodInvocation(node);
  }
}
