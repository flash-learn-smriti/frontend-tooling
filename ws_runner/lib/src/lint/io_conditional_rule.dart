import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/structure.dart';

final RegExp _dartLibrary = RegExp(r'dart\.library');
final RegExp _packageLib = RegExp(r'^packages/([^/]+)/lib/.+\.dart$');

/// The packages that only build for native platforms, where `dart:io` may
/// be imported anywhere in `lib/`.
const Set<String> nativeOnlyPackages = <String>{'test_support'};

/// `smriti/io-conditional`: in `packages/*/lib/`, `import 'dart:io'` sits
/// only in a `*_io.dart` file that a conditional import or export
/// (`if (dart.library.io) '…_io.dart'`) reaches, unless the package is in
/// [nativeOnlyPackages].
class IoConditionalRule extends StructureRule {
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
      if (!_dartLibrary.hasMatch(src)) {
        continue;
      }
      for (final NamespaceDirective d in parseDart(
        path,
        src,
      ).directives.whereType<NamespaceDirective>()) {
        for (final Configuration c in d.configurations) {
          final String? uri = c.uri.stringValue;
          final String? target = uri == null
              ? null
              : resolveUri(path, uri, packageDirs: packages);
          if (target != null) {
            targets.add(target);
          }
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
        nativeOnlyPackages.contains(_packageLib.firstMatch(path)!.group(1))) {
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
