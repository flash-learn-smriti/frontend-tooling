import 'package:agentctl/src/plan/domain/entities/step.dart';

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
