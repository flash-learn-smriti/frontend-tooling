import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/source_comments.dart';

final RegExp _dart = RegExp(r'^(apps|packages|tool)/[^/]+/.+\.dart$');
final RegExp _libraryRoot = RegExp(
  r'^(packages|tool)/[^/]+/lib/([^/]+\.dart|(di|l10n)/.+\.dart)$',
);
final RegExp _packageLib = RegExp('^((packages|tool)/[^/]+/lib)/');
final RegExp _directive = RegExp(
  r'^(ignore(_for_file)?\s*:|lint-allow\b|dart format (off|on)\b|coverage:ignore-|'
  'motion-check:)',
);
const String _ponytail = 'ponytail:';
const int _maxChains = 16;

class _Filter {
  const _Filter(this.show, this.hide);

  final Set<String>? show;
  final Set<String> hide;

  bool accepts(String name) =>
      (show == null || show!.contains(name)) && !hide.contains(name);
}

/// `smriti/comments`: hand-written Dart has no prose comments. Allowed are a
/// `ponytail:` block (with its contiguous same-style continuation lines),
/// analyzer and tool directives (`ignore`, `ignore_for_file`, `lint-allow`,
/// `dart format off/on`, `coverage:ignore-*`, `motion-check:`), and `///` on a declaration a
/// package exports through a public library: `lib/*.dart`, `lib/di/` or
/// `lib/l10n/`, following `export … show/hide`.
class CommentsRule extends LintRule {
  Map<String, String> _sources = const <String, String>{};
  Map<String, List<List<_Filter>>>? _exportIndex;

  Map<String, List<List<_Filter>>> get _exports =>
      _exportIndex ??= _indexExports(_sources);

  @override
  String get id => 'smriti/comments';

  @override
  String get guide => 'docs/guides/code_style.md#Comments';

  @override
  List<String> get covers => const <String>[
    'smriti/comments',
    'prose comment',
    'trailing comment',
  ];

  @override
  bool get needsUnit => true;

  @override
  bool get crossFile => true;

  @override
  bool appliesTo(String path) => _dart.hasMatch(path);

  @override
  bool mayReport(String path, String source) =>
      source.contains('//') || source.contains('/*');

  @override
  void prepare(Map<String, String> sources) {
    _sources = sources;
    _exportIndex = null;
  }

  Map<String, List<List<_Filter>>> _indexExports(Map<String, String> sources) {
    final Map<String, List<List<_Filter>>> exports =
        <String, List<List<_Filter>>>{};
    final List<(String, List<_Filter>)> queue = <(String, List<_Filter>)>[
      for (final String path in sources.keys)
        if (_libraryRoot.hasMatch(path)) (path, <_Filter>[]),
    ];
    final Map<String, List<(_Filter, List<String>)>> parsed =
        <String, List<(_Filter, List<String>)>>{};
    while (queue.isNotEmpty) {
      final (String path, List<_Filter> chain) = queue.removeLast();
      final List<List<_Filter>> chains = exports[path] ??= <List<_Filter>>[];
      if (chains.length >= _maxChains ||
          chains.any((List<_Filter> c) => c.isEmpty)) {
        continue;
      }
      chains.add(chain);
      final String? source = sources[path];
      if (source == null || !source.contains('export')) {
        continue;
      }
      final List<(_Filter, List<String>)> directives = parsed[path] ??=
          _exportsOf(path, source);
      for (final (_Filter filter, List<String> uris) in directives) {
        for (final String uri in uris) {
          final String? target = _resolve(path, uri);
          if (target != null) {
            queue.add((target, <_Filter>[...chain, filter]));
          }
        }
      }
    }
    return exports;
  }

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('//') && !source.contains('/*')) {
      return const <LintViolation>[];
    }
    final List<SourceComment> comments = sourceComments(unit!, source);
    if (comments.isEmpty) {
      return const <LintViolation>[];
    }
    Set<int>? apiOffsets;
    Set<int> api() => apiOffsets ??= _apiDocOffsets(path, unit);
    final List<LintViolation> out = <LintViolation>[];
    bool? ponytailDoc;
    int ponytailLine = -1;
    for (final SourceComment c in comments) {
      if (c.isBlock) {
        ponytailDoc = null;
        out.add(violation(path, c.line, '`/* */` comment; ${_fix(c)}'));
        continue;
      }
      final String body = c.body.trim();
      if (!c.isDoc && _directive.hasMatch(body)) {
        continue;
      }
      if (c.trailing) {
        ponytailDoc = null;
        out.add(violation(path, c.line, 'trailing comment; ${_fix(c)}'));
        continue;
      }
      if (body.startsWith(_ponytail)) {
        ponytailDoc = c.isDoc;
        ponytailLine = c.line;
        continue;
      }
      if (ponytailDoc == c.isDoc && c.line == ponytailLine + 1) {
        ponytailLine = c.line;
        continue;
      }
      ponytailDoc = null;
      if (c.isDoc && api().contains(c.offset)) {
        continue;
      }
      out.add(
        violation(
          path,
          c.line,
          c.isDoc
              ? '`///` on a declaration no public library exports; ${_fix(c)}'
              : 'prose comment; ${_fix(c)}',
        ),
      );
    }
    return out;
  }

  String _fix(SourceComment c) =>
      'delete it and let names carry the meaning, or make a deliberate '
      'limitation `${c.isDoc ? '///' : '//'} ponytail: …`';

  String? _resolve(String from, String uri) {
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
      final String? lib = _packageLib.firstMatch(from)?.group(1);
      if (lib == null || p.posix.basename(p.posix.dirname(lib)) != name) {
        return null;
      }
      return p.posix.join(lib, rest.substring(slash + 1));
    }
    if (_isPlainRelative(uri)) {
      final int slash = from.lastIndexOf('/');
      return slash < 0 ? uri : '${from.substring(0, slash)}/$uri';
    }
    return p.posix.normalize(p.posix.join(p.posix.dirname(from), uri));
  }

  bool _exported(String library, String name) {
    if (name.startsWith('_')) {
      return false;
    }
    return (_exports[library] ?? const <List<_Filter>>[]).any(
      (List<_Filter> chain) => chain.every((_Filter f) => f.accepts(name)),
    );
  }

  Set<int> _apiDocOffsets(String path, CompilationUnit unit) {
    String library = path;
    for (final PartOfDirective d
        in unit.directives.whereType<PartOfDirective>()) {
      final String? uri = d.uri?.stringValue;
      if (uri != null) {
        library = _resolve(path, uri) ?? path;
      }
    }
    if (!_exports.containsKey(library)) {
      return const <int>{};
    }
    final _ApiDocs v = _ApiDocs((String n) => _exported(library, n));
    unit.accept(v);
    return v.offsets;
  }
}

bool _isPlainRelative(String uri) =>
    uri.isNotEmpty &&
    !uri.startsWith('/') &&
    !uri.endsWith('/') &&
    !uri.endsWith('.') &&
    !uri.contains('//') &&
    !uri.contains('./') &&
    !uri.contains(r'\');

List<(_Filter, List<String>)> _exportsOf(String path, String source) {
  final CompilationUnit unit = parseString(
    content: source,
    path: path,
    throwIfDiagnostics: false,
  ).unit;
  return <(_Filter, List<String>)>[
    for (final ExportDirective e
        in unit.directives.whereType<ExportDirective>())
      (
        _filterOf(e.combinators),
        <String>[
          ?e.uri.stringValue,
          for (final Configuration c in e.configurations) ?c.uri.stringValue,
        ],
      ),
  ];
}

_Filter _filterOf(List<Combinator> combinators) {
  Set<String>? show;
  final Set<String> hide = <String>{};
  for (final Combinator c in combinators) {
    switch (c) {
      case ShowCombinator():
        final Set<String> names = <String>{
          for (final SimpleIdentifier n in c.shownNames) n.name,
        };
        show = show == null ? names : show.intersection(names);
      case HideCombinator():
        hide.addAll(<String>[
          for (final SimpleIdentifier n in c.hiddenNames) n.name,
        ]);
    }
  }
  return _Filter(show, hide);
}

class _ApiDocs extends GeneralizingAstVisitor<void> {
  _ApiDocs(this.exported);

  final bool Function(String name) exported;
  final Set<int> offsets = <int>{};

  @override
  void visitAnnotatedNode(AnnotatedNode node) {
    final Comment? doc = node.documentationComment;
    if (doc != null && _isApi(node)) {
      offsets.addAll(<int>[for (final Token t in doc.tokens) t.offset]);
    }
    super.visitAnnotatedNode(node);
  }

  bool _isApi(AnnotatedNode node) {
    if (node is LibraryDirective) {
      return true;
    }
    final List<String>? own = _names(node);
    if (own == null || !own.any(_public)) {
      return false;
    }
    AstNode current = node;
    while (current.parent is! CompilationUnit) {
      final AstNode? parent = current.parent;
      if (parent == null || parent is FunctionBody) {
        return false;
      }
      if (parent is ClassMember ||
          parent is CompilationUnitMember ||
          parent is EnumConstantDeclaration) {
        final List<String>? names = _names(parent);
        if (names == null || !names.any(_public)) {
          return false;
        }
      }
      current = parent;
    }
    final List<String>? top = _names(current);
    return top != null && top.any(exported);
  }

  bool _public(String name) => !name.startsWith('_');

  List<String>? _names(AstNode node) => switch (node) {
    ClassDeclaration(:final ClassNamePart namePart) => <String>[
      namePart.typeName.lexeme,
    ],
    EnumDeclaration(:final ClassNamePart namePart) => <String>[
      namePart.typeName.lexeme,
    ],
    ExtensionTypeDeclaration(:final ClassNamePart namePart) => <String>[
      namePart.typeName.lexeme,
    ],
    MixinDeclaration(:final Token name) => <String>[name.lexeme],
    ExtensionDeclaration(:final Token? name) => <String>[name?.lexeme ?? ''],
    FunctionDeclaration(:final Token name) => <String>[name.lexeme],
    TypeAlias(:final Token name) => <String>[name.lexeme],
    TopLevelVariableDeclaration(:final VariableDeclarationList variables) =>
      <String>[
        for (final VariableDeclaration v in variables.variables) v.name.lexeme,
      ],
    FieldDeclaration(:final VariableDeclarationList fields) => <String>[
      for (final VariableDeclaration v in fields.variables) v.name.lexeme,
    ],
    MethodDeclaration(:final Token name) => <String>[name.lexeme],
    ConstructorDeclaration(:final Token? name) => <String>[name?.lexeme ?? ''],
    EnumConstantDeclaration(:final Token name) => <String>[name.lexeme],
    _ => null,
  };
}
