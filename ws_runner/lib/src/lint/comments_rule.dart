import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/src/host/host_layout.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/removed_test_directive.dart';
import 'package:ws_runner/src/lint/source_comments.dart';
import 'package:ws_runner/src/lint/structure.dart';
import 'package:ws_runner/src/quality/quality_rules.dart';

// quality-ignore: cohesion — appliesTo tests the Dart path pattern with no rule state, and the export index belongs to prepare and check

RegExp get _dart => HostLayout.anyMember(r'.+\.dart$');
final RegExp _libraryRoot = RegExp(
  r'^(packages|tool)/[^/]+/lib/([^/]+\.dart|(di|l10n)/.+\.dart)$',
);
final RegExp _packageLib = RegExp('^((packages|tool)/[^/]+/lib)/');
final RegExp _directive = RegExp(
  r'^(ignore(_for_file)?\s*:|lint-allow\b|'
  '$qualityIgnorePattern|'
  r'dart format (off|on)\b|coverage:ignore-|'
  'motion-check:)',
);
const String _ponytail = 'ponytail:';
const int _maxChains = 16;

class _PonytailRun {
  bool? _doc;
  int _line = -1;

  bool absorb(SourceComment c, String body) {
    if (body.startsWith(_ponytail)) {
      _doc = c.isDoc;
      _line = c.line;
      return true;
    }
    if (_doc != c.isDoc || c.line != _line + 1) {
      return false;
    }
    _line = c.line;
    return true;
  }

  void reset() => _doc = null;
}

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
/// `quality-ignore`, `dart format off/on`, `coverage:ignore-*`, `motion-check:`), and `///` on a declaration a
/// package exports through a public library: `lib/*.dart`, `lib/di/` or
/// `lib/l10n/`, following `export … show/hide`.
class CommentsRule extends LintRule {
  CommentsRule()
    : super(
        id: 'smriti/comments',
        guide: 'docs/guides/code_style.md#Comments',
        covers: const <String>[
          'smriti/comments',
          'prose comment',
          'trailing comment',
        ],
        needsUnit: true,
        crossFile: true,
      );

  Map<String, String> _sources = const <String, String>{};
  Map<String, List<List<_Filter>>>? _exportIndex;

  Map<String, List<List<_Filter>>> get _exports =>
      _exportIndex ??= _indexExports(_sources);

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
    final List<(String, List<_Filter>)> queue = _seeds(sources);
    final Map<String, List<(_Filter, List<String>)>> parsed =
        <String, List<(_Filter, List<String>)>>{};
    while (queue.isNotEmpty) {
      final (String path, List<_Filter> chain) = queue.removeLast();
      final List<List<_Filter>> chains = exports[path] ??= <List<_Filter>>[];
      if (_isSaturated(chains)) {
        continue;
      }
      chains.add(chain);
      queue.addAll(_followExports(path, chain, sources, parsed));
    }
    return exports;
  }

  List<(String, List<_Filter>)> _seeds(Map<String, String> sources) =>
      <(String, List<_Filter>)>[
        for (final String path in sources.keys)
          if (_libraryRoot.hasMatch(path)) (path, <_Filter>[]),
      ];

  List<(String, List<_Filter>)> _followExports(
    String path,
    List<_Filter> chain,
    Map<String, String> sources,
    Map<String, List<(_Filter, List<String>)>> parsed,
  ) {
    final String? source = sources[path];
    if (source == null || !source.contains('export')) {
      return const <(String, List<_Filter>)>[];
    }
    final List<(_Filter, List<String>)> directives = parsed[path] ??=
        _exportsOf(path, source);
    return <(String, List<_Filter>)>[
      for (final (_Filter filter, List<String> uris) in directives)
        for (final String uri in uris)
          if (_resolve(path, uri) case final String target)
            (target, <_Filter>[...chain, filter]),
    ];
  }

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!mayReport(path, source)) {
      return const <LintViolation>[];
    }
    final List<SourceComment> comments = sourceComments(unit!, source);
    if (comments.isEmpty) {
      return const <LintViolation>[];
    }
    Set<int>? apiOffsets;
    Set<int> api() => apiOffsets ??= _apiDocOffsets(path, unit);
    final List<LintViolation> out = <LintViolation>[];
    final _PonytailRun run = _PonytailRun();
    for (final SourceComment c in comments) {
      final String? message = _messageFor(path, c, run, api);
      if (message != null) {
        out.add(violation(path, c.line, message));
      }
    }
    return out;
  }

  String? _messageFor(
    String path,
    SourceComment c,
    _PonytailRun run,
    Set<int> Function() api,
  ) {
    if (c.isBlock) {
      run.reset();
      return '`/* */` comment; ${_fix(c)}';
    }
    final String body = c.body.trim();
    if (_isRemovedTestDirective(path, c)) {
      run.reset();
      return null;
    }
    if (!c.isDoc && _directive.hasMatch(body)) {
      return null;
    }
    if (c.trailing) {
      run.reset();
      return 'trailing comment; ${_fix(c)}';
    }
    if (run.absorb(c, body)) {
      return null;
    }
    run.reset();
    if (c.isDoc && api().contains(c.offset)) {
      return null;
    }
    return c.isDoc
        ? '`///` on a declaration no public library exports; ${_fix(c)}'
        : 'prose comment; ${_fix(c)}';
  }

  bool _isRemovedTestDirective(String path, SourceComment c) =>
      !c.trailing && isTestFile(path) && removedTestName(c.text) != null;

  String? _resolve(String from, String uri) =>
      resolveUri(from, uri, packageDirs: _ownPackageDirs(from));

  Map<String, String> _ownPackageDirs(String from) {
    final String? lib = _packageLib.firstMatch(from)?.group(1);
    if (lib == null) {
      return const <String, String>{};
    }
    final String dir = p.posix.dirname(lib);
    return <String, String>{p.posix.basename(dir): dir};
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
    final AstNode? top = _publicTopLevel(node);
    if (top == null) {
      return false;
    }
    final List<String>? topNames = _names(top);
    return topNames != null && topNames.any(exported);
  }

  AstNode? _publicTopLevel(AstNode node) {
    AstNode current = node;
    while (current.parent is! CompilationUnit) {
      final AstNode? parent = current.parent;
      if (parent == null ||
          parent is FunctionBody ||
          !_isPublicContainer(parent)) {
        return null;
      }
      current = parent;
    }
    return current;
  }

  bool _isPublicContainer(AstNode parent) {
    if (parent is! ClassMember &&
        parent is! CompilationUnitMember &&
        parent is! EnumConstantDeclaration) {
      return true;
    }
    final List<String>? names = _names(parent);
    return names != null && names.any(_public);
  }

  bool _public(String name) => !name.startsWith('_');

  List<String>? _names(AstNode node) => _typeNames(node) ?? _memberNames(node);

  List<String>? _typeNames(AstNode node) => switch (node) {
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
    TypeAlias(:final Token name) => <String>[name.lexeme],
    _ => null,
  };

  List<String>? _memberNames(AstNode node) => switch (node) {
    FunctionDeclaration(:final Token name) => <String>[name.lexeme],
    TopLevelVariableDeclaration(:final VariableDeclarationList variables) =>
      _variableNames(variables),
    FieldDeclaration(:final VariableDeclarationList fields) => _variableNames(
      fields,
    ),
    MethodDeclaration(:final Token name) => <String>[name.lexeme],
    ConstructorDeclaration(:final Token? name) => <String>[name?.lexeme ?? ''],
    EnumConstantDeclaration(:final Token name) => <String>[name.lexeme],
    _ => null,
  };

  List<String> _variableNames(VariableDeclarationList list) => <String>[
    for (final VariableDeclaration v in list.variables) v.name.lexeme,
  ];
}

String _fix(SourceComment c) =>
    'delete it and let names carry the meaning, or make a deliberate '
    'limitation `${c.isDoc ? '///' : '//'} ponytail: …`';

bool _isSaturated(List<List<_Filter>> chains) =>
    chains.length >= _maxChains || chains.any((List<_Filter> c) => c.isEmpty);
