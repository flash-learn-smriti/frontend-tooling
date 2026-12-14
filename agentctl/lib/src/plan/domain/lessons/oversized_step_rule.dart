import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/plan/domain/spec.dart';

List<String> oversizedStepWarnings(
  Plan plan,
  Budgets budgets, {
  Set<String> done = const <String>{},
}) => <String>[
  for (final Chain chain in plan.chains)
    for (final Step step in chain.steps)
      if (!done.contains(step.id) && !step.isHuman && step.fields.isNotEmpty)
        ..._warningsFor(step, budgets),
];

List<String> _warningsFor(Step step, Budgets budgets) {
  final String dir = step.packages.length == 1 ? step.packages.single : '';
  final int libFiles = step.files
      .where((String f) => !f.endsWith('/AGENTS.md') || dir.isEmpty)
      .length;
  final String tests =
      '${step.tests.length} test files, over ${budgets.stepMaxTestFiles} '
      '(config step_max_test_files)';
  final String lib =
      '$libFiles lib files, over ${budgets.stepMaxLibFiles} '
      '(config step_max_lib_files)';
  return <String>[
    if (step.tests.length > budgets.stepMaxTestFiles)
      '${step.id}: $tests: split the step',
    if (libFiles > budgets.stepMaxLibFiles) '${step.id}: $lib: split the step',
  ];
}
