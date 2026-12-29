import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/lint/file_shape.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/structure.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

// quality-ignore: cohesion — mayReport counts type keywords and appliesTo filters app paths, and neither reads the member index or family cache

const List<String> _keywords = <String>['class', 'mixin', 'enum', 'extension'];

final RegExp _mentionsClosedFamily = RegExp('sealed|reezed');

Map<String, List<String>> _groupByMember(Iterable<String> paths) {
  final Map<String, List<String>> byMember = <String, List<String>>{};
  for (final String path in paths) {
    (byMember[memberDir(path) ?? ''] ??= <String>[]).add(path);
  }
  return byMember;
}

/// `smriti/one-public-type`: a file under an app's or a package's `lib/`
/// declares at most one public class, mixin, enum or extension type, besides
/// the public subtypes of a `sealed` or `@freezed` class of its package.
/// An `Action` that binds an intent declared in the same file belongs with
/// it (`docs/guides/interactions.md#Writing one`).
/// A form bloc's `inputs.dart` holds all its formz inputs.
/// Split the rest into their own files or `part` files, or make them private.
class OnePublicTypeRule extends StructureRule {
  OnePublicTypeRule()
    : super(
        id: 'smriti/one-public-type',
        guide: layoutLintGuide,
        covers: const <String>[
          'smriti/one-public-type',
          'second public type',
          'one public type',
        ],
        needsUnit: true,
        crossFile: true,
      );

  Map<String, String> _sources = const <String, String>{};
  Map<String, List<String>>? _members;
  Map<String, Set<String>> _families = const <String, Set<String>>{};

  @override
  bool appliesTo(String path) =>
      isAppLibSource(path) && !path.endsWith('/inputs.dart');

  @override
  bool mayReport(String path, String source) {
    int count = 0;
    for (final String keyword in _keywords) {
      int from = source.indexOf(keyword);
      while (from >= 0) {
        if (++count >= 2) {
          return true;
        }
        from = source.indexOf(keyword, from + keyword.length);
      }
    }
    return false;
  }

  @override
  void prepare(Map<String, String> sources) {
    _sources = sources;
    _members = null;
    _families = <String, Set<String>>{};
  }

  Set<String> _familiesOf(String member) =>
      _families[member] ??= _indexMember(member);

  Set<String> _indexMember(String member) {
    final Map<String, List<String>> members = _members ??= _groupByMember(
      _sources.keys,
    );
    final Set<String> names = <String>{};
    for (final String path in members[member] ?? const <String>[]) {
      final String source = _sources[path]!;
      if (!_mentionsClosedFamily.hasMatch(source)) {
        continue;
      }
      for (final CompilationUnitMember d in parseDart(
        path,
        source,
      ).declarations) {
        if (isClosedFamily(d)) {
          names.add(typeNameOf(d)!);
        }
      }
    }
    return names;
  }

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    final Set<String> families = <String>{
      ..._familiesOf(memberDir(path) ?? ''),
      for (final CompilationUnitMember d in unit!.declarations)
        if (isClosedFamily(d)) typeNameOf(d)!,
    };
    final Set<String> local = <String>{
      for (final CompilationUnitMember d in unit.declarations) ?typeNameOf(d),
    };
    final List<CompilationUnitMember> roots = <CompilationUnitMember>[
      for (final CompilationUnitMember d in unit.declarations)
        if (_isPublicRoot(d, families, local)) d,
    ];
    if (roots.length < 2) {
      return const <LintViolation>[];
    }
    final String first = typeNameOf(roots.first)!;
    return <LintViolation>[
      for (final CompilationUnitMember d in roots.skip(1))
        at(
          path,
          unit,
          d,
          '${typeNameOf(d)} is a second public type beside $first; move it to '
          'its own file or a `part` file, or make it private',
        ),
    ];
  }
}

bool _isPublicRoot(
  CompilationUnitMember d,
  Set<String> families,
  Set<String> local,
) {
  final String? name = typeNameOf(d);
  return name != null &&
      isPublicName(name) &&
      supertypesOf(d).intersection(families).isEmpty &&
      !_bindsLocalIntent(d, local);
}

bool _bindsLocalIntent(CompilationUnitMember d, Set<String> local) {
  if (d is! ClassDeclaration) {
    return false;
  }
  final NamedType? parent = d.extendsClause?.superclass;
  if (parent == null || !parent.name.lexeme.endsWith('Action')) {
    return false;
  }
  return (parent.typeArguments?.arguments ?? const <TypeAnnotation>[]).any(
    (TypeAnnotation t) => t is NamedType && local.contains(t.name.lexeme),
  );
}
