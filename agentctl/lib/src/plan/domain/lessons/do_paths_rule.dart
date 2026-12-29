import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';

final RegExp _dartToken = RegExp(r'`([^`\s]+\.dart)`');

const List<String> _generated = <String>[
  '.g.dart',
  '.freezed.dart',
  '.gr.dart',
  '.config.dart',
  '.mocks.dart',
];

const String _undeclared = 'which is not in files:, read: or tests:';

List<String> doPathIssues(Step step) {
  final List<String> declared = <String>[
    for (final String r in <String>[...step.files, ...step.read])
      r.split('#').first,
    for (final TestSpec t in step.tests) t.file,
    ...step.goldens,
    ...step.bench,
    if (step.exemplar.isNotEmpty) step.exemplar,
  ];
  final String section = markdownSection(step.body, 'Do') ?? '';
  return <String>[
    for (final String line in section.split('\n'))
      if (line.startsWith('- ')) ..._bulletIssues(step, line, declared),
  ];
}

List<String> _bulletIssues(Step step, String line, List<String> declared) =>
    <String>[
      for (final RegExpMatch m in _dartToken.allMatches(line))
        if (!_generated.any(m[1]!.endsWith) &&
            !declared.any((String d) => d == m[1] || d.endsWith('/${m[1]}')))
          '${step.path}: Do names `${m[1]}`, $_undeclared',
    ];
