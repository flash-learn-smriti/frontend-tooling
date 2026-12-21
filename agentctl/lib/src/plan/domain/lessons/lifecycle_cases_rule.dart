import 'package:agentctl/src/plan/domain/spec.dart';

final RegExp _teardown = RegExp(r'\b(close|dispose|cancel|stop)\s*\(');
final RegExp _afterTeardown = RegExp(
  r'\bafter\b.*\b(close|dispose|cancel|stop)',
  caseSensitive: false,
);
final RegExp _inFlight = RegExp(
  r'\b(close|dispose|cancel|stop)\w*\b.*\b(while|during)\b|in[- ]flight',
  caseSensitive: false,
);
final RegExp _secondStart = RegExp(
  r'\b(second|concurrent|twice|re-?entrant)\b',
  caseSensitive: false,
);

List<String> lifecycleCaseIssues(Step step) {
  final String? method = _teardown.firstMatch(step.stubs)?.group(1);
  if (method == null) {
    return <String>[];
  }
  final List<String> cases = <String>[
    for (final TestSpec spec in step.tests) ...spec.cases,
  ];
  bool covered(RegExp pattern) => cases.any(pattern.hasMatch);
  final List<String> missing = <String>[
    if (!covered(_afterTeardown)) 'a call after $method',
    if (!covered(_inFlight)) '$method while a call is in flight',
    if (!covered(_secondStart)) 'a second concurrent start',
  ];
  if (missing.isEmpty) {
    return <String>[];
  }
  final String message =
      '${step.path}: stubs declare $method(), so the cases need lifecycle '
      'examples: ${missing.join(', ')}';
  return <String>[message];
}
