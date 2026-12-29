import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

class QualityContext {
  QualityContext(
    Map<String, String> sources, {
    Set<String>? targets,
    this.packageName,
    bool Function(String path)? isSource,
    Map<String, Object?> evidence = const <String, Object?>{},
  }) : sources = Map<String, String>.unmodifiable(sources),
       isSource = isSource ?? sources.containsKey,
       targets = Set<String>.unmodifiable(targets ?? sources.keys),
       evidence = Map<String, Object?>.unmodifiable(evidence);

  final Map<String, String> sources;
  final Set<String> targets;
  final String? Function(String directory)? packageName;
  final bool Function(String path) isSource;
  final Map<String, Object?> evidence;
  final QualityLog _log = QualityLog();
  final Map<String, CompilationUnit> _units = <String, CompilationUnit>{};
  final Map<String, List<AstNode>> _functions = <String, List<AstNode>>{};
  late final Map<String, String> _packagePaths = _buildPackagePaths();
  Map<String, List<String>>? _libraries;

  CompilationUnit unit(String path) => _units.putIfAbsent(path, () {
    final String? source = sources[path];
    if (source == null) {
      throw ArgumentError.value(path, 'path', 'Unknown source');
    }
    final ParseStringResult result = parseString(
      content: source,
      path: path,
      throwIfDiagnostics: false,
    );
    if (result.errors.isNotEmpty) {
      throw FormatException(
        'Invalid Dart syntax in $path: ${result.errors.first.message}',
      );
    }
    return result.unit;
  });

  Iterable<AstNode> functions(String path) => _functions.putIfAbsent(path, () {
    final List<AstNode> found = <AstNode>[];
    unit(path).accept(_CallableVisitor(found));
    return List<AstNode>.unmodifiable(found);
  });

  List<QualityFinding> get findings => _log.findings;

  Map<String, String> get missing => _log.missing;

  Map<String, List<String>> get libraries => _libraries ??= _buildLibraries();

  Iterable<LibraryImport> imports(String path, CompilationUnit unit) sync* {
    for (final ImportDirective directive
        in unit.directives.whereType<ImportDirective>()) {
      for (final String resolved in resolveDirective(path, directive)) {
        yield LibraryImport(resolved, directive);
      }
    }
  }

  Iterable<String> resolveDirective(
    String path,
    NamespaceDirective directive,
  ) sync* {
    for (final StringLiteral uri in <StringLiteral>[
      directive.uri,
      for (final Configuration config in directive.configurations) config.uri,
    ]) {
      final String? resolved = resolve(path, uri.stringValue ?? '');
      if (resolved != null) {
        yield resolved;
      }
    }
  }

  String? resolve(String from, String uri) {
    if (uri.startsWith('dart:')) {
      return null;
    }
    final String? candidate = uri.startsWith('package:')
        ? _resolvePackageUri(uri)
        : _resolveRelativeUri(from, uri);
    return candidate != null && sources.containsKey(candidate)
        ? candidate
        : null;
  }

  String? _resolvePackageUri(String uri) {
    final List<String> packageUri = uri.substring('package:'.length).split('/');
    if (packageUri.length < 2) {
      return null;
    }
    final String package = packageUri.removeAt(0);
    final String suffix = packageUri.join('/');
    final String? packageRoot = _packagePaths[package];
    if (packageRoot != null) {
      return '${packageRoot}lib/$suffix';
    }
    final bool singlePackageFallback =
        _packagePaths.isEmpty && sources.containsKey('lib/$suffix');
    return singlePackageFallback ? 'lib/$suffix' : null;
  }

  String? _resolveRelativeUri(String from, String uri) {
    final List<String> pieces = <String>[];
    final List<String> all = <String>[
      ...from.split('/')..removeLast(),
      ...uri.split('/'),
    ];
    for (final String piece in all) {
      if (piece == '.' || piece.isEmpty) {
        continue;
      }
      if (piece != '..') {
        pieces.add(piece);
      } else if (pieces.isEmpty) {
        return null;
      } else {
        pieces.removeLast();
      }
    }
    return pieces.join('/');
  }

  void report(String rule, String path, int offset, String message) {
    if (!targets.contains(path)) {
      return;
    }
    final String? source = sources[path];
    if (source == null) {
      return;
    }
    final int safeOffset = offset.clamp(0, source.length);
    final int line = unit(path).lineInfo.getLocation(safeOffset).lineNumber;
    _log.findings.add(QualityFinding(rule, path, line, message));
  }

  void unavailable(String rule, String reason) =>
      _log.unavailable(rule, reason);

  Map<String, String> _buildPackagePaths() {
    final Map<String, String> paths = <String, String>{};
    final Set<String> seen = <String>{};
    for (final String path in sources.keys) {
      final int index = path.startsWith('lib/') ? 0 : path.indexOf('/lib/');
      if (index < 0) {
        continue;
      }
      final String directory = path.substring(0, index);
      if (!seen.add(directory)) {
        continue;
      }
      final String name =
          packageName?.call(directory) ?? directory.split('/').last;
      if (name.isNotEmpty) {
        paths.putIfAbsent(name, () => directory.isEmpty ? '' : '$directory/');
      }
    }
    return Map<String, String>.unmodifiable(paths);
  }

  Map<String, List<String>> _buildLibraries() {
    final Map<String, List<String>> owners = <String, List<String>>{};
    for (final String path in sources.keys) {
      final CompilationUnit parsed = unit(path);
      for (final PartDirective directive
          in parsed.directives.whereType<PartDirective>()) {
        final String? part = resolve(path, directive.uri.stringValue ?? '');
        if (part != null) {
          owners.putIfAbsent(path, () => <String>[path]).add(part);
        }
      }
    }
    final Set<String> parts = owners.values
        .expand((List<String> paths) => paths.skip(1))
        .toSet();
    final Map<String, List<String>> result = <String, List<String>>{};
    for (final String path in sources.keys) {
      if (!parts.contains(path)) {
        result[path] = List<String>.unmodifiable(
          owners[path] ?? <String>[path],
        );
      }
    }
    return Map<String, List<String>>.unmodifiable(result);
  }
}

/// What a run found: rule findings, and the rules whose evidence is missing.
class QualityLog {
  final List<QualityFinding> findings = <QualityFinding>[];
  final Map<String, String> missing = <String, String>{};

  void unavailable(String rule, String reason) =>
      missing.putIfAbsent(rule, () => reason);
}

class LibraryImport {
  const LibraryImport(this.path, this.directive);

  final String path;
  final ImportDirective directive;
  String get prefix => directive.prefix?.name ?? '';

  bool exposes(String name) => directive.exposes(name);
}

extension NamespaceVisibility on NamespaceDirective {
  bool exposes(String name) {
    if (name.startsWith('_')) {
      return false;
    }
    for (final Combinator combinator in combinators) {
      if (combinator is ShowCombinator &&
          !combinator.shownNames.any(
            (SimpleIdentifier item) => item.name == name,
          )) {
        return false;
      }
      if (combinator is HideCombinator &&
          combinator.hiddenNames.any(
            (SimpleIdentifier item) => item.name == name,
          )) {
        return false;
      }
    }
    return true;
  }
}

class QualityFinding {
  const QualityFinding(this.rule, this.path, this.line, this.message);

  final String rule;
  final String path;
  final int line;
  final String message;
}

bool _emptyBody(FunctionBody body) =>
    body is EmptyFunctionBody ||
    (body is BlockFunctionBody && body.block.statements.isEmpty);

class _CallableVisitor extends RecursiveAstVisitor<void> {
  _CallableVisitor(this.found);
  final List<AstNode> found;

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    if (!_emptyBody(node.functionExpression.body)) {
      found.add(node);
    }
    super.visitFunctionDeclaration(node);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (!_emptyBody(node.body)) {
      found.add(node);
    }
    super.visitMethodDeclaration(node);
  }

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    if (!_emptyBody(node.body)) {
      found.add(node);
    }
    super.visitConstructorDeclaration(node);
  }

  @override
  void visitFunctionExpression(FunctionExpression node) {
    if (node.parent is! FunctionDeclaration && !_emptyBody(node.body)) {
      found.add(node);
    }
    super.visitFunctionExpression(node);
  }
}
