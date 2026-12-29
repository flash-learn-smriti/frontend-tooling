import 'package:agentctl/src/plan/domain/entities/step.dart';

String greenTask(Step s) => switch (s.tdd) {
  'none' =>
    'Carry out every bullet of **Do**. This step has no red phase; '
        'you may delete test files that only covered deleted code, '
        'never edit one.',
  'refactor' =>
    'Carry out every bullet of **Do**. This step has no red phase: '
        'you may move and split code and test files as the step '
        'says. Every test case keeps its exact name, and you '
        'never change, weaken or delete an assertion. The '
        '`verify:` commands must pass.',
  _ =>
    "The step's tests are committed and frozen. Make them pass "
        'and finish every bullet of **Do**, without touching any test '
        'file. Replace every `tdd-stub`.',
};
