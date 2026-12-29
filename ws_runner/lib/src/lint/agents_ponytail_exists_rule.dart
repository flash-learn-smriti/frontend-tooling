import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/src/host/host_layout.dart';
import 'package:ws_runner/src/lint/doc_blocks.dart';
import 'package:ws_runner/src/lint/lib_sources.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';

// quality-ignore: cohesion — appliesTo and reportsOn only match paths and hold no state, and the rest works on the lib index

bool _isDocPath(String path) =>
    HostLayout.packagePattern(r'(?:AGENTS|README)\.md$').hasMatch(path) ||
    HostLayout.appPattern(r'AGENTS\.md$').hasMatch(path);
final RegExp _citation = RegExp('`ponytail:` (in|on) `([^`]+)`');
final RegExp _symbol = RegExp(r'^_?[A-Za-z]\w*(?:\.[A-Za-z_]\w*)?$');
const String _marker = 'ponytail:';

RegExp get _workspacePath => HostLayout.appLib;

/// ponytail: declarations are matched textually at line start and any
/// `ponytail:` substring counts, so a call site or a non-comment marker can
/// pass where a real declaration is missing.
class AgentsPonytailExistsRule extends LintRule {
  AgentsPonytailExistsRule()
    : super(
        id: 'smriti/agents-ponytail-exists',
        guide: 'docs/guides/code_style.md#Comments',
        covers: const <String>['smriti/agents-ponytail-exists'],
        crossFile: true,
      );

  _LibIndex _index = _LibIndex(const <String, String>{});

  @override
  bool appliesTo(String path) => reportsOn(path) || isDartSource(path);

  @override
  bool reportsOn(String path) => _isDocPath(path);

  @override
  bool mayReport(String path, String source) => source.contains(_marker);

  @override
  void prepare(Map<String, String> sources) {
    _index = _LibIndex(sources);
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
    final String pkg = _packageOf(path);
    final List<LintViolation> out = <LintViolation>[];
    final DocBlocks blocks = DocBlocks();
    final List<String> lines = source.split('\n');
    for (int i = 0; i < lines.length; i++) {
      final String line = lines[i];
      if (blocks.region(line.trim()) != DocRegion.prose ||
          !line.contains(_marker)) {
        continue;
      }
      out.addAll(_citationViolations(path, pkg, i + 1, line));
    }
    return out;
  }

  List<LintViolation> _citationViolations(
    String path,
    String pkg,
    int line,
    String text,
  ) {
    final List<LintViolation> out = <LintViolation>[];
    for (final RegExpMatch m in _citation.allMatches(text)) {
      final String token = m.group(2)!;
      final LintViolation? v = m.group(1) == 'in'
          ? _checkFile(path, pkg, line, token)
          : _checkSymbol(path, pkg, line, token);
      if (v != null) {
        out.add(v);
      }
    }
    return out;
  }

  LintViolation? _checkFile(String path, String pkg, int line, String token) {
    if (!token.endsWith('.dart')) {
      return null;
    }
    if (_workspacePath.hasMatch(token)) {
      return (_index.sourceOf(token)?.contains(_marker) ?? false)
          ? null
          : _stale(path, line, token);
    }
    final String rel = token.startsWith('lib/') ? token.substring(4) : token;
    for (final _LibFile f in _index.libFiles(pkg)) {
      if ((f.rel == rel || f.rel.endsWith('/$rel')) && f.hasPonytail) {
        return null;
      }
    }
    return _stale(path, line, token);
  }

  LintViolation? _checkSymbol(String path, String pkg, int line, String token) {
    if (!_symbol.hasMatch(token)) {
      return null;
    }
    final List<String> parts = token.split('.');
    final List<_LibFile> declaring = _index.declaring(pkg, parts.first);
    final bool ok = parts.length == 1
        ? declaring.any((_LibFile f) => f.hasPonytail)
        : declaring.any(
            (_LibFile f) => f.hasPonytail && _mentions(f.text, parts[1]),
          );
    return ok ? null : _stale(path, line, token);
  }

  LintViolation _stale(String path, int line, String token) => violation(
    path,
    line,
    'AGENTS.md cites a ponytail: in $token that the code no longer carries; '
    'add the ponytail: or drop the claim',
  );
}

bool _mentions(String text, String word) =>
    text.contains(word) &&
    RegExp('\\b${RegExp.escape(word)}\\b').hasMatch(text);

RegExp _declaration(String name) {
  final String n = RegExp.escape(name);
  return RegExp(
    r'^\s*(?:(?:abstract|sealed|base|final|interface|mixin)\s+)*'
    r'(?:class|mixin|enum|typedef|extension)\s+'
    '$n'
    r'\b'
    r'|^\s*(?!return\b|await\b|throw\b|new\b|else\b|yield\b)'
    r'(?:[\w<>?,]+\s+)*'
    '$n'
    r'\s*[(<=;]',
    multiLine: true,
  );
}

String _packageOf(String path) {
  final List<String> parts = p.posix.split(path);
  return '${parts[0]}/${parts[1]}';
}

class _LibIndex {
  _LibIndex(this._sources);

  final Map<String, String> _sources;
  final Map<String, List<_LibFile>> _libs = <String, List<_LibFile>>{};
  final Map<String, List<_LibFile>> _declarers = <String, List<_LibFile>>{};

  String? sourceOf(String path) => _sources[path];

  List<_LibFile> libFiles(String pkg) => _libs.putIfAbsent(pkg, () {
    final String prefix = '$pkg/lib/';
    return <_LibFile>[
      for (final MapEntry<String, String> e in _sources.entries)
        if (e.key.startsWith(prefix) && e.key.endsWith('.dart'))
          _LibFile(
            e.key.substring(prefix.length),
            e.value,
            e.value.contains(_marker),
          ),
    ];
  });

  List<_LibFile> declaring(String pkg, String name) =>
      _declarers.putIfAbsent('$pkg|$name', () {
        final RegExp decl = _declaration(name);
        return <_LibFile>[
          for (final _LibFile f in libFiles(pkg))
            if (f.text.contains(name) && decl.hasMatch(f.text)) f,
        ];
      });
}

class _LibFile {
  const _LibFile(this.rel, this.text, this.hasPonytail);

  final String rel;
  final String text;
  final bool hasPonytail;
}
