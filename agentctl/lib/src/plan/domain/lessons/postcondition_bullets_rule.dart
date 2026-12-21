import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';

final RegExp _postcondition = RegExp(r'^- (Delete|Move|Export)\b');

const String _advice =
    'is a postcondition no gate checks: state it as deletes:, moves: or '
    'exports:, which the check and green gates verify';

List<String> postconditionBulletWarnings(Step step) {
  final String section = markdownSection(step.body, 'Do') ?? '';
  return <String>[
    for (final String line in section.split('\n'))
      if (_postcondition.hasMatch(line))
        '${step.path}: Do bullet "${line.substring(2).trim()}" $_advice',
  ];
}
