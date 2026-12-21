import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/src/agents/export_walker.dart';
import 'package:ws_runner/src/lint/lib_sources.dart';

const String _kDesignDir = 'packages/design';
const String _kSourcePrefix = '$_kDesignDir/lib/src/';
const String _kWidgetsDir = 'widgets';
const List<String> _kWidgetSuffixes = <String>[
  'Widget',
  'InheritedNotifier',
  'InheritedModel',
];

List<String> widgetIndexLines(Map<String, String> files) {
  const String barrel = '$_kDesignDir/lib/design.dart';
  // ponytail: without a design.dart barrel, or one with no export directives, every widget class under src/ is indexed.
  final Set<String>? exported = _reexportsAnything(files[barrel], barrel)
      ? ExportWalker(_kDesignDir, 'design', files).namesOf(barrel)
      : null;
  final Map<String, List<String>> byDir = <String, List<String>>{};
  for (final String key in files.keys) {
    if (!key.startsWith(_kSourcePrefix) || !isDartSource(key)) {
      continue;
    }
    final List<String> names = _exportedWidgetNames(files[key]!, key, exported);
    if (names.isNotEmpty) {
      byDir.putIfAbsent(_directoryOf(key), () => <String>[]).addAll(names);
    }
  }
  final List<String> lines = <String>[
    '| Directory | Widgets |',
    '| --- | --- |',
  ];
  for (final String label in byDir.keys.toList()..sort()) {
    final List<String> names = byDir[label]!..sort();
    final String cells = names.map((String n) => '`$n`').join(', ');
    lines.add('| `$label` | $cells |');
  }
  return lines;
}

bool _reexportsAnything(String? barrelSource, String barrel) =>
    barrelSource != null &&
    parseDart(
      barrelSource,
      barrel,
    ).directives.whereType<ExportDirective>().isNotEmpty;

String _directoryOf(String key) {
  final List<String> segments = p.posix
      .relative(key, from: _kSourcePrefix)
      .split('/');
  final List<String> dirs = segments.first == _kWidgetsDir
      ? segments.sublist(1)
      : segments;
  return dirs.length > 1 ? '${dirs.first}/' : './';
}

List<String> _exportedWidgetNames(
  String source,
  String path,
  Set<String>? exported,
) {
  final CompilationUnit unit = parseDart(source, path);
  return <String>[
    for (final ClassDeclaration c
        in unit.declarations.whereType<ClassDeclaration>())
      if ((exported == null || exported.contains(c.namePart.typeName.lexeme)) &&
          _isWidget(c))
        c.namePart.typeName.lexeme,
  ];
}

// ponytail: a class extending a custom base is missed unless the base name
// ends in Widget, InheritedNotifier or InheritedModel.
bool _isWidget(ClassDeclaration c) {
  final String? base = c.extendsClause?.superclass.name.lexeme;
  return base != null && _kWidgetSuffixes.any(base.endsWith);
}
