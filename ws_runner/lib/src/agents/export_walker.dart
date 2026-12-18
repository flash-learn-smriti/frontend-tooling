import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/src/lint/lib_sources.dart';

const String _l10nMarker = '/lib/l10n/';

class ExportWalker {
  ExportWalker(this._packageDir, this._ownName, this._files);

  final String _packageDir;
  final String _ownName;
  final Map<String, String> _files;
  final Set<String> _visited = <String>{};
  final List<String> reexports = <String>[];

  Set<String> namesOf(String path) {
    if (!_visited.add(path)) {
      return <String>{};
    }
    final String? source = _files[path];
    if (source == null) {
      return <String>{};
    }
    final CompilationUnit unit = parseDart(source, path);
    final Set<String> names = _declaredIn(unit);
    for (final PartDirective part
        in unit.directives.whereType<PartDirective>()) {
      final String? target = _targetOf(path, part.uri.stringValue);
      final String? source = target == null || isGeneratedDart(target)
          ? null
          : _files[target];
      if (source != null) {
        names.addAll(_declaredIn(parseDart(source, target!)));
      }
    }
    for (final ExportDirective export
        in unit.directives.whereType<ExportDirective>()) {
      names.addAll(_exported(path, export));
    }
    return names;
  }

  Set<String> _exported(String from, ExportDirective export) {
    final String? uri = export.uri.stringValue;
    if (uri == null) {
      return <String>{};
    }
    final String? target = _targetOf(from, uri);
    if (target == null) {
      reexports.add(_withShow(uri, export.combinators));
      return <String>{};
    }
    if (_isReadable(target)) {
      return _filter(namesOf(target), export.combinators);
    }
    reexports.add(
      _withShow(
        'package:$_ownName/${target.substring('$_packageDir/lib/'.length)}',
        export.combinators,
      ),
    );
    return <String>{};
  }

  String? _targetOf(String from, String? uri) {
    if (uri == null) {
      return null;
    }
    final Uri parsed = Uri.parse(uri);
    if (!parsed.hasScheme) {
      return p.posix.normalize(p.posix.join(p.posix.dirname(from), uri));
    }
    if (parsed.scheme != 'package') {
      return null;
    }
    final String rest = uri.substring('package:'.length);
    final int slash = rest.indexOf('/');
    if (slash < 0 || rest.substring(0, slash) != _ownName) {
      return null;
    }
    return '$_packageDir/lib/${rest.substring(slash + 1)}';
  }

  bool _isReadable(String target) =>
      _files.containsKey(target) &&
      (!isGeneratedDart(target) || target.contains(_l10nMarker));

  String _withShow(String uri, List<Combinator> combinators) {
    final List<String> shown = <String>[
      for (final ShowCombinator c in combinators.whereType<ShowCombinator>())
        for (final SimpleIdentifier id in c.shownNames) id.name,
    ];
    return shown.isEmpty ? uri : '$uri show ${shown.join(', ')}';
  }
}

CompilationUnit parseDart(String source, String path) =>
    parseString(content: source, path: path, throwIfDiagnostics: false).unit;

Set<String> _declaredIn(CompilationUnit unit) => unit.declarations
    .expand(_declaredBy)
    .where((String name) => !name.startsWith('_'))
    .toSet();

Iterable<String> _declaredBy(CompilationUnitMember member) {
  if (member is TopLevelVariableDeclaration) {
    return member.variables.variables.map(
      (VariableDeclaration v) => v.name.lexeme,
    );
  }
  final String? name = _declaredName(member);
  return name == null ? const <String>[] : <String>[name];
}

String? _declaredName(CompilationUnitMember member) => switch (member) {
  ClassDeclaration() => member.namePart.typeName.lexeme,
  MixinDeclaration() => member.name.lexeme,
  EnumDeclaration() => member.namePart.typeName.lexeme,
  ExtensionTypeDeclaration() => member.namePart.typeName.lexeme,
  TypeAlias() => member.name.lexeme,
  ExtensionDeclaration() => member.name?.lexeme,
  FunctionDeclaration() when !member.isGetter && !member.isSetter =>
    member.name.lexeme,
  _ => null,
};

Set<String> _filter(Set<String> names, List<Combinator> combinators) {
  Set<String> out = names;
  for (final Combinator combinator in combinators) {
    if (combinator is ShowCombinator) {
      final Set<String> shown = combinator.shownNames
          .map((SimpleIdentifier id) => id.name)
          .toSet();
      out = out.where(shown.contains).toSet();
    } else if (combinator is HideCombinator) {
      final Set<String> hidden = combinator.hiddenNames
          .map((SimpleIdentifier id) => id.name)
          .toSet();
      out = out.where((String name) => !hidden.contains(name)).toSet();
    }
  }
  return out;
}
