import 'package:ws_runner/ws_runner.dart';

const String kTestPath = 'packages/foo/test/a_test.dart';

List<int> violationLines(
  LintRule rule,
  String source, {
  String path = kTestPath,
}) => <int>[
  for (final LintViolation v in LintEngine(<LintRule>[
    rule,
  ]).run(<String, String>{path: source}))
    v.line,
];

List<String> violationMessages(
  LintRule rule,
  String source, {
  String path = kTestPath,
}) => <String>[
  for (final LintViolation v in LintEngine(<LintRule>[
    rule,
  ]).run(<String, String>{path: source}))
    '${v.line} ${v.message}',
];
