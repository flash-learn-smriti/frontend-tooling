import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;

import 'package:ws_runner/src/host/host_layout.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/structure.dart';

final RegExp _dartLibrary = RegExp(r'dart\.library');
RegExp get _packageLib => HostLayout.packagePattern(r'lib/.+\.dart$');

/// `smriti/io-conditional`: in a package's `lib/`, `import 'dart:io'` sits
/// only in a `*_io.dart` file that a conditional import or export
/// (`if (dart.library.io) '…_io.dart'`) reaches, unless the package is in
/// the host's `native_only` packages.
class IoConditionalRule extends StructureRule {
  IoConditionalRule({Set<String> nativeOnly = const <String>{}})
    : _nativeOnlyNames = nativeOnly;

  final Set<String> _nativeOnlyNames;
  Map<String, String> _sources = const <String, String>{};
  Set<String>? _conditional;

  @override
  String get id => 'smriti/io-conditional';

  @override
  String get guide => 'docs/guides/architecture.md#Lint rules';
  @override
  List<String> get covers => const <String>[
    'smriti/io-conditional',
    'dart:io',
    'dart.library.io',
    '_io.dart',
  ];

  @override
  bool get needsUnit => true;

  @override
  bool get crossFile => true;

  @override
  bool appliesTo(String path) => _packageLib.hasMatch(path);

  @override
  bool mayReport(String path, String source) => source.contains('dart:io');

  @override
  void prepare(Map<String, String> sources) {
    _sources = sources;
    _conditional = null;
  }

  Set<String> _conditionalTargets() {
    final Map<String, String> packages = packageDirsByConvention(_sources.keys);
    final Set<String> targets = <String>{};
    for (final MapEntry<String, String>(key: String path, value: String src)
        in _sources.entries) {
      if (_dartLibrary.hasMatch(src)) {
        targets.addAll(_targetsIn(path, src, packages));
      }
    }
    return targets;
  }

  List<String> _targetsIn(
    String path,
    String src,
    Map<String, String> packages,
  ) {
    final List<String> targets = <String>[];
    for (final NamespaceDirective d in parseDart(
      path,
      src,
    ).directives.whereType<NamespaceDirective>()) {
      for (final Configuration c in d.configurations) {
        final String? target = _resolveConfiguration(path, c, packages);
        if (target != null) {
          targets.add(target);
        }
      }
    }
    return targets;
  }

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('dart:io') ||
        _nativeOnlyNames.contains(
          p.posix.basename(_packageLib.firstMatch(path)!.group(1)!),
        )) {
      return const <LintViolation>[];
    }
    final bool ioFile = p.posix.basename(path).endsWith('_io.dart');
    return <LintViolation>[
      for (final UriDirective d in directivesOf(unit!))
        if (d.node is ImportDirective && d.uri == 'dart:io')
          if (!ioFile)
            violation(
              path,
              d.line,
              "`import 'dart:io'` outside a `*_io.dart` file; move the IO "
              'into `<name>_io.dart` behind a conditional import',
            )
          else if (!(_conditional ??= _conditionalTargets()).contains(path))
            violation(
              path,
              d.line,
              'no conditional import reaches this file; import it as '
              "`if (dart.library.io) '${p.posix.basename(path)}'`",
            ),
    ];
  }
}

String? _resolveConfiguration(
  String path,
  Configuration c,
  Map<String, String> packages,
) {
  final String? uri = c.uri.stringValue;
  return uri == null ? null : resolveUri(path, uri, packageDirs: packages);
}
