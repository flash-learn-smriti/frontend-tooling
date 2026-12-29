import 'package:agentctl/src/plan/domain/breaking_symbols.dart';
import 'package:agentctl/src/plan/domain/existing_tests.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

final RegExp _growBullet = RegExp(
  r'^- (?:Add|Register|Append|Insert|Push)\b.*?\b(?:to|in|into) `(\w+)`',
);

final RegExp _sizePin = RegExp(r'hasLength\(\d+\)');

String existingTestsSection(Workspace ws, Step step) {
  final List<String> symbols = <String>[
    for (final BreakingSymbol s in breakingSymbols(step)) s.name,
  ];
  final List<String> dirs = stepTestScopeDirs(ws, step.packages);
  final List<ExistingTestHit> hits = existingTestHits(ws, dirs, symbols);
  final Set<String> grown = _grownCollections(step);
  final List<String> pins = _sizePinLines(ws, dirs, grown);
  const String scope =
      'Test code that names a symbol this step deletes, renames or re-signs '
      '(from the Do list and `stubs:`), searched in `test/`, `integration_test/` '
      "and `test/harness/` of the step's packages and of the packages that depend on them. "
      'Each file below is edited to match the step, or its reason for staying as it is goes in `notes`.';
  const String pinScope =
      'Size pins on a collection the Do list grows (`hasLength(<n>)` in the files above): '
      'update the count or explain it in `notes`.';
  return <String>[
    scope,
    if (hits.isEmpty)
      '- none found.'
    else
      for (final ExistingTestHit h in hits)
        '- `${h.file}:${h.line}` — `${h.symbol}`',
    if (grown.isNotEmpty) ...<String>[
      pinScope,
      if (pins.isEmpty) '- none found.' else pins.join('\n'),
    ],
  ].join('\n\n');
}

Set<String> _grownCollections(Step step) => <String>{
  for (final String line in (markdownSection(step.body, 'Do') ?? '').split(
    '\n',
  ))
    if (_growBullet.firstMatch(line) case final RegExpMatch m?) m[1]!,
};

List<String> _sizePinLines(
  Workspace ws,
  List<String> dirs,
  Set<String> grown,
) => _sizePinsIn(<String, String>{
  for (final String file in testFilesIn(ws, dirs)) file: ws.read(file),
}, grown);

List<String> _sizePinsIn(Map<String, String> sources, Set<String> grown) =>
    <String>[
      for (final MapEntry<String, String> source in sources.entries)
        for (final (int, String) line in source.value.split('\n').indexed)
          if (_sizePinLine(source.key, line, grown) case final String pinLine)
            pinLine,
    ];

String? _sizePinLine(String file, (int, String) line, Set<String> grown) {
  if (_sizePin.stringMatch(line.$2) case final String pin?) {
    if (_grownBy(line.$2, grown) case final String collection?) {
      return '- `$file:${line.$1 + 1}` — `$pin` on `$collection`';
    }
  }
  return null;
}

String? _grownBy(String line, Set<String> grown) {
  for (final String name in grown) {
    if (RegExp(r'\b' + RegExp.escape(name) + r'\b').hasMatch(line)) {
      return name;
    }
  }
  return null;
}
