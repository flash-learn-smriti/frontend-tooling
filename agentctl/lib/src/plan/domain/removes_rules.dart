import 'package:agentctl/src/plan/domain/entities/step.dart';

List<String> removesShapeIssues(Step step) {
  final Object? removes = step.fields['removes'];
  if (removes == null) {
    return const <String>[];
  }
  String issue(String key) =>
      'removes: only tests: and ponytails: lists of strings (found $key)';
  if (removes is! Map) {
    return <String>[issue('removes')];
  }
  return <String>[
    for (final MapEntry<dynamic, dynamic> e in removes.entries)
      if ((e.key != 'tests' && e.key != 'ponytails') ||
          e.value is! List ||
          (e.value as List<Object?>).any((Object? v) => v is! String))
        issue('${e.key}'),
  ];
}
