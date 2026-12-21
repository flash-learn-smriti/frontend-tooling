import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'package:ws_runner/src/host/host_config.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

/// `smriti/notification-bypass`: outside the configured owner members, `lib/`
/// never names the overlay bloc and never calls `.create(` in a file that
/// names the notification repository interface. Off without
/// `lint.notification_bypass`.
///
/// ponytail: unresolved parsing cannot type `.create(`'s receiver, so a file
/// that names the repository interface owns every `.create(` it calls.
class NotificationBypassRule extends AstLintRule {
  // ignore: prefer_initializing_formals
  NotificationBypassRule({NotificationBypassConfig? config}) : _config = config;

  final NotificationBypassConfig? _config;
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
      _config != null &&
      isAppLibSource(path) &&
      !_config.owners.any((String o) => path.startsWith('$o/'));

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    final NotificationBypassConfig? config = _config;
    if (config == null) {
      return const <LintViolation>[];
    }
    final String overlayName = config.overlayClass;
    final String repositoryName = config.repositoryClass;
    final bool overlay = source.contains(overlayName);
    final bool repository = source.contains(repositoryName);
    if (!overlay && !repository) {
      return const <LintViolation>[];
    }
    final _Uses v = _Uses(overlayName, repository: repository);
    unit!.accept(v);
    return <LintViolation>[
      for (final AstNode n in v.overlay)
        at(
          path,
          unit,
          n,
          '`$overlayName` outside its owners; post through '
          '`${config.notifier}`',
        ),
      for (final AstNode n in v.creates)
        at(
          path,
          unit,
          n,
          '`$repositoryName.create` outside its owners; post through '
          '`${config.notifier}`',
        ),
    ];
  }
}

class _Uses extends RecursiveAstVisitor<void> {
  _Uses(this.overlayName, {required this.repository});

  final String overlayName;
  final bool repository;
  final List<AstNode> overlay = <AstNode>[];
  final List<AstNode> creates = <AstNode>[];

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (node.name == overlayName) {
      overlay.add(node);
    }
    super.visitSimpleIdentifier(node);
  }

  @override
  void visitNamedType(NamedType node) {
    if (node.name.lexeme == overlayName) {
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
