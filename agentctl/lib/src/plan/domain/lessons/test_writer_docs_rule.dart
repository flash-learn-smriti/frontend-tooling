import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart' show markdownSection;

final RegExp _docName = RegExp(r'[^\s`()\[\],;"]+\.md\b');

const String _message =
    'a test-writer step cannot edit docs; move the doc edit to a tdd: none step';

List<String> testWriterDocIssues(Step step) {
  if (step.tests.isEmpty) {
    return const <String>[];
  }
  final Set<String> names = <String>{};
  for (final String line in (markdownSection(step.body, 'Do') ?? '').split(
    '\n',
  )) {
    if (line.startsWith('- ')) {
      names.addAll(
        _docName.allMatches(line).map((RegExpMatch m) => m.group(0)!),
      );
    }
  }
  return <String>[
    for (final String name in names) '${step.path}: Do names $name: $_message',
  ];
}
