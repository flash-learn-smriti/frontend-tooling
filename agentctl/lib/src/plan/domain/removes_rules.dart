import 'package:agentctl/src/core/dart_source.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/plan/domain/postcondition_rules.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

const Set<String> _listKeys = <String>{'tests', 'ponytails', 'files'};

List<String> removesShapeIssues(Step step) {
  final Object? removes = step.fields['removes'];
  if (removes == null) {
    return const <String>[];
  }
  String issue(String key) =>
      'removes: only tests:, ponytails: and files: lists of strings '
      '(found $key)';
  if (removes is! Map) {
    return <String>[issue('removes')];
  }
  return <String>[
    for (final MapEntry<dynamic, dynamic> e in removes.entries)
      if (!_listKeys.contains(e.key) ||
          e.value is! List ||
          (e.value as List<Object?>).any((Object? v) => v is! String))
        issue('${e.key}'),
  ];
}

List<String> caseNamesIn(String src) => <String>[
  for (final String d in testDeclarations(src))
    if (!d.startsWith('group: ')) d.substring(d.indexOf(': ') + 2),
];

List<String> derivedRemovesTests(Workspace ws, Step step) =>
    <String>{...step.removesTests, ..._removedCaseNames(ws, step)}.toList();

Set<String> _removedCaseNames(Workspace ws, Step step) {
  final Set<String> names = <String>{};
  for (final String path in _removedTestPaths(ws, step)) {
    if (ws.exists(path)) {
      names.addAll(caseNamesIn(ws.read(path)));
    }
  }
  return names;
}

List<String> _removedTestPaths(Workspace ws, Step step) {
  final List<String> packageDirs = <String>[
    for (final String name in step.packages)
      if (ws.packageDir(name) case final String dir) dir,
  ];
  return <String>[
    for (final String entry in step.removesFiles)
      if (entry.endsWith('_test.dart'))
        if (resolveStepPath(entry, packageDirs) case final String path) path,
  ];
}
