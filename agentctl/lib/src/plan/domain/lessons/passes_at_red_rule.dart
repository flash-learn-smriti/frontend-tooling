import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

final RegExp _backticked = RegExp('`([^`]+)`');
final RegExp _identifierPath = RegExp(
  r'^[A-Za-z_]\w*(?:<[^`]*>)?(?:\.[A-Za-z_]\w*(?:<[^`]*>)?)*(?:\(\))?$',
);
const String _advice =
    'which already exists at base: list the case in passes_at_red: '
    'if it passes before the change';
final RegExp _typeArguments = RegExp('<[^`]*>');

String? caseSubject(String testCase) {
  for (final RegExpMatch match in _backticked.allMatches(testCase)) {
    final String token = match.group(1)!.trim();
    if (!_identifierPath.hasMatch(token)) {
      continue;
    }
    return token
        .replaceAll('()', '')
        .replaceAll(_typeArguments, '')
        .split('.')
        .last;
  }
  return null;
}

List<String> passesAtRedWarnings(
  Workspace ws,
  Step step, {
  required bool Function(String packageDir, String symbol) atBase,
}) {
  if (step.tdd == 'none' || step.tdd == 'characterize') {
    return <String>[];
  }
  if (step.packages.length != 1) {
    return <String>[];
  }
  final String? dir = ws.packageDir(step.packages.single);
  if (dir == null) {
    return <String>[];
  }
  return <String>[
    for (final TestSpec spec in step.tests)
      for (final String testCase in spec.cases)
        ..._passesAtRedWarning(step, dir, testCase, atBase),
  ];
}

List<String> _passesAtRedWarning(
  Step step,
  String dir,
  String testCase,
  bool Function(String packageDir, String symbol) atBase,
) {
  if (step.passesAtRed.contains(testCase)) {
    return <String>[];
  }
  final String? subject = caseSubject(testCase);
  if (subject == null || !atBase(dir, subject)) {
    return <String>[];
  }
  return <String>['${step.path}: case "$testCase" tests `$subject`, $_advice'];
}
