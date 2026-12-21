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

List<String> derivedRemovesTests(Workspace ws, Step step) {
  final List<String> packageDirs = <String>[
    for (final String name in step.packages)
      if (ws.packageDir(name) case final String dir) dir,
  ];
  final Set<String> names = <String>{...step.removesTests};
  for (final String entry in step.removesFiles) {
    final String? path = entry.endsWith('_test.dart')
        ? resolveStepPath(entry, packageDirs)
        : null;
    if (path != null && ws.exists(path)) {
      names.addAll(caseNamesIn(ws.read(path)));
    }
  }
  return names.toList();
}
