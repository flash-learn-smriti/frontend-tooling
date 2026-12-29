import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/structure.dart';

final RegExp _memberDart = RegExp(
  r'^(apps|packages)/[^/]+/(lib|test|integration_test)/.+\.dart$',
);
final RegExp _lib = RegExp(r'^(apps|packages)/[^/]+/lib/.+\.dart$');
const Set<String> _owners = <String>{'bloc.dart', 'cubit.dart'};
const Set<String> _parts = <String>{
  'bloc.dart',
  'cubit.dart',
  'events.dart',
  'states.dart',
  'inputs.dart',
};

/// `smriti/bloc-barrel-import`: outside its own directory, the `bloc.dart`,
/// `cubit.dart`, `events.dart`, `states.dart` and `inputs.dart` of a bloc or
/// cubit directory are imported only through its `barrel.dart`.
class BlocBarrelImportRule extends StructureRule {
  Set<String> _blocDirs = const <String>{};
  Map<String, String> _packages = const <String, String>{};

  @override
  String get id => 'smriti/bloc-barrel-import';

  @override
  String get guide => 'docs/guides/state_management.md#Bloc directory layout';

  @override
  List<String> get covers => const <String>[
    'smriti/bloc-barrel-import',
    'barrel.dart',
  ];

  @override
  bool get needsUnit => true;

  @override
  bool get crossFile => true;

  @override
  bool appliesTo(String path) => _memberDart.hasMatch(path);

  @override
  void prepare(Map<String, String> sources) {
    _blocDirs = <String>{
      for (final String path in sources.keys)
        if ((path.endsWith('/bloc.dart') || path.endsWith('/cubit.dart')) &&
            _lib.hasMatch(path) &&
            _owners.contains(p.posix.basename(path)))
          p.posix.dirname(path),
    };
    _packages = packageDirsByConvention(_blocDirs);
  }

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (_blocDirs.isEmpty) {
      return const <LintViolation>[];
    }
    final String here = p.posix.dirname(path);
    final List<LintViolation> out = <LintViolation>[];
    for (final UriDirective d in directivesOf(unit!)) {
      if (d.node is! NamespaceDirective) {
        continue;
      }
      final String? target = _foreignPart(path, d.uri, here);
      if (target != null) {
        out.add(violation(path, d.line, _barrelMessage(d.uri, target)));
      }
    }
    return out;
  }

  String? _foreignPart(String path, String uri, String here) {
    final String? target = resolveUri(path, uri, packageDirs: _packages);
    if (target == null) {
      return null;
    }
    final bool isForeign = p.posix.dirname(target) != here;
    final bool isPart =
        _blocDirs.contains(p.posix.dirname(target)) &&
        _parts.contains(p.posix.basename(target));
    return isForeign && isPart ? target : null;
  }

  String _barrelMessage(String uri, String target) =>
      'import `${p.posix.dirname(uri)}/barrel.dart` instead of '
      '`${p.posix.basename(target)}`';
}
