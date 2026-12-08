import 'package:agentctl/src/gates/domain/case_subject.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/domain/subject_double.dart';
import 'package:agentctl/src/plan/domain/breaking_symbols.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';

Set<String> subjectNames(StepContext ctx) => <String>{
  for (final BreakingSymbol s in breakingSymbols(ctx.step))
    if (s.origin == BreakingOrigin.stubs) s.name,
};

List<String> stepTestFiles(StepContext ctx) => <String>[
  for (final String file in <String>{
    for (final TestSpec t in ctx.step.tests) t.file,
  })
    if (ctx.ws.exists(file)) file,
];

List<({String file, SubjectDouble hit})> subjectDoubleHits(StepContext ctx) {
  final Set<String> subjects = subjectNames(ctx);
  if (subjects.isEmpty) {
    return const <({String file, SubjectDouble hit})>[];
  }
  return <({String file, SubjectDouble hit})>[
    for (final String file in stepTestFiles(ctx))
      for (final SubjectDouble h in subjectDoubles(subjects, ctx.ws.read(file)))
        (file: file, hit: h),
  ];
}

List<String> casesMissingSubject(StepContext ctx) {
  final Set<String> subjects = subjectNames(ctx);
  return <String>[
    for (final String file in stepTestFiles(ctx))
      for (final String c in casesWithoutSubject(subjects, ctx.ws.read(file)))
        'case $c never reaches the subject',
  ];
}

List<String> subjectDoubleProblems(
  List<({String file, SubjectDouble hit})> hits,
) => <String>[
  for (final ({String file, SubjectDouble hit}) h in hits)
    'test doubles the subject ${h.hit.type} at ${h.file}:${h.hit.line}',
];
