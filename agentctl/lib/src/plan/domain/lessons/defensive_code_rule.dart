import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';

final RegExp _defensive = RegExp(
  "unreachable|just in case|defensive|can't happen|cannot happen|should never",
  caseSensitive: false,
);

const String _advice =
    'prescribes unreachable or defensive code: drop it or name the mechanism '
    'that reaches it';

List<String> defensiveCodeWarnings(Step step) {
  final String section = markdownSection(step.body, 'Do') ?? '';
  return <String>[
    for (final String line in section.split('\n'))
      if (line.startsWith('- ') && _defensive.hasMatch(line))
        '${step.path}: Do bullet "${line.substring(2).trim()}" $_advice',
  ];
}
