import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/plan/domain/lessons/agents_md_rule.dart';
import 'package:agentctl/src/plan/domain/lessons/defensive_code_rule.dart';
import 'package:agentctl/src/plan/domain/lessons/do_paths_rule.dart';
import 'package:agentctl/src/plan/domain/lessons/duplicate_test_rule.dart';
import 'package:agentctl/src/plan/domain/lessons/goldens_declared_rule.dart';
import 'package:agentctl/src/plan/domain/lessons/lifecycle_cases_rule.dart';
import 'package:agentctl/src/plan/domain/lessons/lint_verify_rule.dart';
import 'package:agentctl/src/plan/domain/lessons/passes_at_red_rule.dart';
import 'package:agentctl/src/plan/domain/lessons/postcondition_bullets_rule.dart';
import 'package:agentctl/src/plan/domain/lessons/test_support_owner_rule.dart';
import 'package:agentctl/src/plan/domain/lessons/test_writer_docs_rule.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';

typedef SymbolAtBase = bool Function(String packageDir, String symbol);

List<String> lessonIssues(Workspace ws, Plan plan, Step step) => <String>[
  ...doPathIssues(step),
  ...testWriterDocIssues(step),
  ...duplicateTestIssues(ws, step),
  ...testSupportOwnerIssues(ws, plan, step),
  ...agentsMdIssues(ws, step),
  ...lintVerifyIssues(step),
  ...goldensDeclaredIssues(ws, step),
  ...lifecycleCaseIssues(step),
];

List<String> lessonWarnings(
  Workspace ws,
  Plan plan, {
  SymbolAtBase? atBase,
  Set<String> done = const <String>{},
}) => <String>[
  for (final Step step in _pending(plan, done)) ...<String>[
    ...defensiveCodeWarnings(step),
    ...postconditionBulletWarnings(step),
    if (atBase != null) ...passesAtRedWarnings(ws, step, atBase: atBase),
  ],
];

Future<SymbolAtBase> symbolsAtBase(
  Workspace ws,
  Plan plan, {
  required GitRepositoryInterface git,
  Set<String> done = const <String>{},
}) async {
  final Either<Failure, String> mb = await git.mergeBase(
    'HEAD',
    'origin/${HostProfile.current.baseBranch}',
  );
  final String base = mb.fold(
    (_) => 'HEAD',
    (String v) => v.isEmpty ? 'HEAD' : v,
  );
  final Set<String> found = <String>{};
  final Set<String> asked = <String>{};
  for (final Step step in _pending(plan, done)) {
    final String? dir = step.packages.length == 1
        ? ws.packageDir(step.packages.single)
        : null;
    if (dir == null) {
      continue;
    }
    for (final TestSpec t in step.tests) {
      for (final String c in t.cases) {
        final String? symbol = caseSubject(c);
        if (symbol == null || !asked.add('$dir\u0000$symbol')) {
          continue;
        }
        final Either<Failure, String> hit = await git.out(<String>[
          'grep',
          '-l',
          '-w',
          '-e',
          symbol,
          base,
          '--',
          '$dir/lib',
        ]);
        if (hit.fold((_) => false, (String o) => o.trim().isNotEmpty)) {
          found.add('$dir\u0000$symbol');
        }
      }
    }
  }
  return (String dir, String symbol) => found.contains('$dir\u0000$symbol');
}

Iterable<Step> _pending(Plan plan, Set<String> done) => <Step>[
  for (final Chain chain in plan.chains)
    for (final Step step in chain.steps)
      if (!done.contains(step.id) && !step.isHuman && step.fields.isNotEmpty)
        step,
];
