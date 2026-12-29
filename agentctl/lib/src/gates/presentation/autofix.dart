import 'package:agentctl/src/core/dart_source.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';

Future<List<String>> touchedDartFiles(
  StepContext ctx, {
  bool tests = true,
}) async => <String>[
  for (final Change c in await ctx.changesSinceBase())
    if (_isTouched(ctx, c, tests: tests)) c.path,
];

bool _isTouched(StepContext ctx, Change c, {required bool tests}) {
  if (c.status == 'D') {
    return false;
  }
  final bool kindWanted = tests || !c.isTest;
  final bool inScope =
      c.isDart && !isGenerated(c.path) && ctx.inStepPackages(c.path);
  return kindWanted && inScope && ctx.ws.exists(c.path);
}

Future<void> fixAndFormat(StepContext ctx, {bool tests = true}) async {
  final List<String> touched = await touchedDartFiles(ctx, tests: tests);
  if (touched.isEmpty) {
    return;
  }
  await ctx.ws.run('dart', <String>['fix', '--apply', ...touched]);
  await ctx.ws.run('dart', <String>['format', ...touched]);
}
