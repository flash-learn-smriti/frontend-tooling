import 'package:analyzer/dart/ast/ast.dart';
import 'package:ws_runner/src/quality/context.dart';

Map<String, List<MapEntry<String, ExtensionDeclaration>>> indexHelperExtensions(
  QualityContext context,
  List<String> paths,
) {
  final Map<String, List<MapEntry<String, ExtensionDeclaration>>>
  extensionsByType = <String, List<MapEntry<String, ExtensionDeclaration>>>{};
  for (final String path in paths) {
    for (final ExtensionDeclaration extension
        in context.unit(path).declarations.whereType<ExtensionDeclaration>()) {
      final TypeAnnotation? extendedType = extension.onClause?.extendedType;
      if (_isHelperExtension(extension) &&
          extendedType is NamedType &&
          extendedType.importPrefix == null) {
        extensionsByType
            .putIfAbsent(
              extendedType.name.lexeme,
              () => <MapEntry<String, ExtensionDeclaration>>[],
            )
            .add(MapEntry<String, ExtensionDeclaration>(path, extension));
      }
    }
  }
  return extensionsByType;
}

bool _isHelperExtension(ExtensionDeclaration extension) =>
    extension.name == null || extension.name!.lexeme.startsWith('_');
