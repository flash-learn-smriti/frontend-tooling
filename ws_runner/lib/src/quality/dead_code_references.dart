import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

const String deadCodeRule = 'dead-code';

typedef DeadCodeId = (String, int, ElementKind);

DeadCodeId? deadCodeId(Element? element) {
  final Element? declaration = switch (element?.baseElement) {
    final PropertyAccessorElement accessor when accessor.isOriginVariable =>
      accessor.variable,
    final ConstructorElement constructor => constructor.enclosingElement,
    final FieldElement field => field.enclosingElement,
    final Element other => other,
    null => null,
  };
  final Fragment? fragment = declaration?.firstFragment;
  final String? path = fragment?.libraryFragment?.source.fullName;
  return path == null ? null : (path, fragment!.offset, declaration!.kind);
}

bool isEntryPoint(AnnotatedNode node) =>
    node.metadata.any(
      (Annotation a) => switch (a.name.name.split('.').last) {
        'InjectableInit' ||
        'singleton' ||
        'Singleton' ||
        'lazySingleton' ||
        'LazySingleton' ||
        'injectable' ||
        'Injectable' ||
        'module' => true,
        'pragma' =>
          a.elementAnnotation
                  ?.computeConstantValue()
                  ?.getField('name')
                  ?.toStringValue()
                  ?.endsWith(':entry-point') ??
              false,
        _ => false,
      },
    ) ||
    node.metadata.any(
      (Annotation a) => a.name.name.endsWith('InjectableInit.microPackage'),
    );

class DeadCodeReferences extends GeneralizingAstVisitor<void> {
  final Set<DeadCodeId> keys = <DeadCodeId>{};
  final Set<String> dynamicNames = <String>{};

  void add(Element? element) {
    final DeadCodeId? key = deadCodeId(element);
    if (key != null) {
      keys.add(key);
      if (element?.enclosingElement is InstanceElement) {
        final DeadCodeId? owner = deadCodeId(element!.enclosingElement);
        if (owner != null) {
          keys.add(owner);
        }
      }
    }
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (node.thisOrAncestorOfType<ClassDeclaration>() == null) {
      super.visitMethodDeclaration(node);
    }
  }

  @override
  void visitNode(AstNode node) {
    add(_referencedElement(node));
    if (node is CompoundAssignmentExpression) {
      add(node.readElement);
      add(node.writeElement);
    }
    _addDynamicName(node);
    super.visitNode(node);
  }

  void _addDynamicName(AstNode node) {
    final String? name = _dynamicMemberName(node);
    if (name != null) {
      dynamicNames.add(name);
    }
  }
}

Element? _referencedElement(AstNode node) => switch (node) {
  SimpleIdentifier() => node.element,
  NamedType() => node.element,
  ConstructorReferenceNode() => node.element,
  Annotation() => node.element,
  PatternField() => node.element,
  MethodReferenceExpression() => node.element,
  FunctionExpressionInvocation() => node.element,
  _ => null,
};

String? _dynamicMemberName(AstNode node) => switch (node) {
  MethodInvocation(
    :final SimpleIdentifier methodName,
    :final Expression? realTarget,
  )
      when methodName.element == null &&
          realTarget?.staticType is DynamicType =>
    methodName.name,
  PropertyAccess(
    :final SimpleIdentifier propertyName,
    :final Expression realTarget,
  )
      when propertyName.element == null &&
          realTarget.staticType is DynamicType =>
    propertyName.name,
  PrefixedIdentifier(
    :final SimpleIdentifier identifier,
    :final SimpleIdentifier prefix,
  )
      when identifier.element == null && prefix.staticType is DynamicType =>
    identifier.name,
  _ => null,
};
