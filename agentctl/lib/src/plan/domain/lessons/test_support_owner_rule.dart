import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

const String _supportDir = '/test/support/';

List<String> testSupportOwnerIssues(Workspace ws, Plan plan, Step step) {
  final Iterable<String> support = step.files.where(
    (String f) => f.contains(_supportDir),
  );
  if (support.isEmpty) {
    return const <String>[];
  }
  final Set<String> owned = _earlierPaths(plan, step);
  return <String>[
    for (final String f in support)
      if (!ws.exists(f) && !owned.contains(f))
        '${step.path}: files: $f does not exist and no earlier step in the chain creates it',
  ];
}

Set<String> _earlierPaths(Plan plan, Step step) {
  for (final Chain chain in plan.chains) {
    final int index = chain.steps.indexWhere((Step s) => s.id == step.id);
    if (index >= 0) {
      return <String>{
        for (final Step s in chain.steps.take(index)) ...s.files,
        for (final Step s in chain.steps.take(index))
          for (final TestSpec t in s.tests) t.file,
      };
    }
  }
  return <String>{};
}
