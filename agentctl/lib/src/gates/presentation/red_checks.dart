part of 'red_gate.dart';

Future<List<String>> _duplicateDoubles(StepContext ctx) async {
  final List<String> touched = (await touchedDartFiles(ctx))
      .where((String f) => f.contains('/test/'))
      .toList();
  if (touched.isEmpty) {
    return const <String>[];
  }
  return <String>[
    for (final String v in await customLintViolations(ctx.ws, touched))
      if (v.contains('smriti/duplicate-test-double') ||
          v.startsWith('ws lint failed'))
        v,
  ];
}

void _classify(
  String name,
  Iterable<TestOutcome> hits,
  List<Map<String, String>> wrongReason,
  List<Map<String, String>> unclassified, {
  required String? body,
  required Set<String> subjects,
}) {
  final String error =
      <String>[
        for (final TestOutcome t in hits)
          if (t.errors.isNotEmpty) t.errors.first,
      ].firstOrNull ??
      '';
  final String line = _headline(error);
  final FailureKind kind = failureKind(error);
  if (kind == FailureKind.harness) {
    final ({String hint, String line}) cause = harnessError(error)!;
    wrongReason.add(<String, String>{
      'case': name,
      'kind': FailureKind.harness.name,
      'error': cause.line.trim(),
      'hint': cause.hint,
    });
    return;
  }
  final String? form = body == null ? null : tautologyForm(body, subjects);
  if (form == 'self-comparison' ||
      (form == 'no-subject' && kind == FailureKind.assertion)) {
    wrongReason.add(<String, String>{
      'case': name,
      'kind': 'tautology',
      'error': line,
      'hint':
          'the case ${form == 'self-comparison' ? 'compares two calls of the subject' : 'asserts without reaching the subject'}; see $tautologyDocs',
    });
    return;
  }
  if (kind == FailureKind.unknown) {
    unclassified.add(<String, String>{'case': name, 'error': line});
  }
}

String _headline(String error) {
  final List<String> lines = <String>[
    for (final String l in error.split('\n'))
      if (l.trim().isNotEmpty && !l.startsWith('══')) l.trim(),
  ];
  if (lines.isEmpty) {
    return '';
  }
  final bool leadIn = lines.first.startsWith('The following ');
  return leadIn && lines.length > 1 ? lines[1] : lines.first;
}

List<String> _goldenSetupProblems(StepContext ctx) {
  final Set<String> dirs = <String>{
    for (final String g in ctx.step.goldens)
      for (final String d in ctx.packageDirs)
        if (g.startsWith('$d/')) d,
  };
  return <String>[
    for (final String dir in dirs)
      if (!_declaresGoldenTag(ctx, '$dir/dart_test.yaml'))
        '$dir/dart_test.yaml does not declare the golden tag',
  ];
}

bool _declaresGoldenTag(StepContext ctx, String file) {
  if (!ctx.ws.exists(file)) {
    return false;
  }
  try {
    final Object? doc = loadYaml(ctx.ws.read(file));
    final Object? tags = doc is YamlMap ? doc['tags'] : null;
    return tags is YamlMap && tags.containsKey('golden');
  } on YamlException {
    return false;
  }
}
