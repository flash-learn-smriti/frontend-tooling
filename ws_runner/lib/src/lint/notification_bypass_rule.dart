import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

final RegExp _owners = RegExp('^packages/(notifications|storage)/');

const String _repository = 'AppNotificationRepositoryInterface';
const String _overlay = 'NotificationOverlayBloc';

/// `smriti/notification-bypass`: outside `packages/notifications` and
/// `packages/storage`, `lib/` never names `NotificationOverlayBloc` and never
/// calls `.create(` in a file that names `AppNotificationRepositoryInterface`.
///
/// ponytail: unresolved parsing cannot type `.create(`'s receiver, so a file
/// that names the repository interface owns every `.create(` it calls.
class NotificationBypassRule extends AstLintRule {
  @override
  String get id => 'smriti/notification-bypass';

  @override
  String get guide => 'docs/guides/error_handling.md#Lint rules';

  @override
  List<String> get covers => const <String>[
    'smriti/notification-bypass',
    'NotificationOverlayBloc',
    'AppNotificationRepositoryInterface',
  ];

  @override
  bool appliesTo(String path) =>
      isAppLibSource(path) && !_owners.hasMatch(path);

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    final bool overlay = source.contains(_overlay);
    final bool repository = source.contains(_repository);
    if (!overlay && !repository) {
      return const <LintViolation>[];
    }
    final _Uses v = _Uses(repository: repository);
    unit!.accept(v);
    return <LintViolation>[
      for (final AstNode n in v.overlay)
        at(
          path,
          unit,
          n,
          '`$_overlay` outside `notifications`; post through the '
          '`AppNotifier.show`',
        ),
      for (final AstNode n in v.creates)
        at(
          path,
          unit,
          n,
          '`$_repository.create` outside `notifications`; post through the '
          '`AppNotifier.show`',
        ),
    ];
  }
}

class _Uses extends RecursiveAstVisitor<void> {
  _Uses({required this.repository});

  final bool repository;
  final List<AstNode> overlay = <AstNode>[];
  final List<AstNode> creates = <AstNode>[];

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (node.name == _overlay) {
      overlay.add(node);
    }
    super.visitSimpleIdentifier(node);
  }

  @override
  void visitNamedType(NamedType node) {
    if (node.name.lexeme == _overlay) {
      overlay.add(node);
    }
    super.visitNamedType(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (repository && node.target != null && node.methodName.name == 'create') {
      creates.add(node);
    }
    super.visitMethodInvocation(node);
  }
}
