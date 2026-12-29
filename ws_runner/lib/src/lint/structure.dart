import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;

import 'package:ws_runner/src/host/host_layout.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/plain_relative_uri.dart';

/// The guide section the layer and package-structure rules enforce.
const String architectureLintGuide = 'docs/guides/architecture.md#Lint rules';

/// The guide section the bloc and page rules enforce.
const String stateLintGuide = 'docs/guides/state_management.md#Lint rules';

/// The workspace member directory holding the root-relative [path], such as
/// `packages/core`, or `null`.
String? memberDir(String path) {
  for (final String root in HostLayout.memberRoots) {
    if (path.startsWith(root)) {
      final int slash = path.indexOf('/', root.length);
      return slash > root.length ? path.substring(0, slash) : null;
    }
  }
  return null;
}

/// Whether the posix [path] names a file called `pubspec.yaml`.
bool isPubspecPath(String path) =>
    path.endsWith('pubspec.yaml') &&
    (path.length == 12 || path.codeUnitAt(path.length - 13) == 0x2F);

/// The root-relative file a directive [uri] in [fromPath] names, or `null`
/// for a `dart:` or an unknown package. A `package:<name>/` uri resolves to
/// the workspace member whose directory is named `<name>` ([packageDirs]
/// overrides that).
String? resolveUri(
  String fromPath,
  String uri, {
  Map<String, String> packageDirs = const <String, String>{},
}) {
  if (uri.startsWith('dart:')) {
    return null;
  }
  if (uri.startsWith('package:')) {
    final String rest = uri.substring('package:'.length);
    final int slash = rest.indexOf('/');
    if (slash < 0) {
      return null;
    }
    final String name = rest.substring(0, slash);
    final String? dir = packageDirs[name];
    if (dir == null) {
      return null;
    }
    return '$dir/lib/${rest.substring(slash + 1)}';
  }
  if (isPlainRelativeUri(uri) && isPlainRelativeUri(fromPath)) {
    final int slash = fromPath.lastIndexOf('/');
    return slash < 0 ? uri : '${fromPath.substring(0, slash)}/$uri';
  }
  return p.posix.normalize(p.posix.join(p.posix.dirname(fromPath), uri));
}

/// Package name → member directory for every `pubspec.yaml` in [sources].
Map<String, String> packageDirsOf(Map<String, String> sources) =>
    <String, String>{
      for (final String path in sources.keys)
        if (isPubspecPath(path))
          if (memberDir(path) case final String dir)
            dir.substring(dir.lastIndexOf('/') + 1): dir,
    };

/// Package name → member directory, guessed from the member directories
/// [paths] fall in.
Map<String, String> packageDirsByConvention(Iterable<String> paths) =>
    <String, String>{
      for (final String path in paths)
        if (memberDir(path) case final String dir)
          dir.substring(dir.lastIndexOf('/') + 1): dir,
    };

/// One import, export or part directive of a unit.
typedef UriDirective = ({UriBasedDirective node, String uri, int line});

/// The import, export and part directives of [unit] with their line.
List<UriDirective> directivesOf(CompilationUnit unit) => <UriDirective>[
  for (final UriBasedDirective d
      in unit.directives.whereType<UriBasedDirective>())
    if (d.uri.stringValue != null)
      (
        node: d,
        uri: d.uri.stringValue!,
        line: unit.lineInfo.getLocation(d.offset).lineNumber,
      ),
];

/// [source] parsed without resolution.
CompilationUnit parseDart(String path, String source) =>
    parseString(content: source, path: path, throwIfDiagnostics: false).unit;

/// The 1-based line of [node] in [unit].
int lineOf(CompilationUnit unit, AstNode node) =>
    unit.lineInfo.getLocation(node.offset).lineNumber;

/// Whether [unit] is a `part of` file.
bool isPartFile(CompilationUnit unit) =>
    unit.directives.any((Directive d) => d is PartOfDirective);

/// The name of the class [c] extends, or `null`.
String? superclassOf(ClassDeclaration c) =>
    c.extendsClause?.superclass.name.lexeme;

/// Whether [c] extends a bloc or a cubit: its superclass is named
/// `…Bloc`, `…Cubit` or `BlocBase`.
bool isBlocClass(ClassDeclaration c) {
  final String? s = superclassOf(c);
  return s != null &&
      (s.endsWith('Bloc') || s.endsWith('Cubit') || s == 'BlocBase');
}

/// Whether [e] is an `extension … on` a bloc or a cubit, by name.
bool isBlocExtension(ExtensionDeclaration e) {
  final TypeAnnotation? on = e.onClause?.extendedType;
  if (on is! NamedType) {
    return false;
  }
  final String n = on.name.lexeme;
  return n.endsWith('Bloc') || n.endsWith('Cubit');
}

/// A rule over parsed Dart that reports at a node's line.
abstract class StructureRule extends LintRule {
  const StructureRule({
    required super.id,
    required super.guide,
    super.covers = const <String>[],
    super.needsUnit = false,
    super.crossFile = false,
  });

  /// [message] at [node]'s line.
  LintViolation at(
    String path,
    CompilationUnit unit,
    AstNode node,
    String message,
  ) => violation(path, lineOf(unit, node), message);
}
