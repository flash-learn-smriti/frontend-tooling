import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:test/test.dart';
import 'package:ws_runner/src/quality/quality_ignore.dart';

QualityIgnores _parse(String source) => parseQualityIgnores(
  parseString(content: source, throwIfDiagnostics: false).unit,
  source,
);

List<String> _issues(String source) => <String>[
  for (final QualityIgnoreIssue issue in _parse(source).issues)
    '${issue.line} ${issue.message}',
];

void main() {
  const String reason = 'the callers pass each argument separately';

  test('reads an own-line directive with each accepted separator', () {
    for (final String sep in <String>['—', '–', '--', '-']) {
      final QualityIgnores parsed = _parse(
        '// quality-ignore: parameter-count $sep $reason\nvoid f() {}\n',
      );
      expect(parsed.issues, isEmpty, reason: sep);
      expect(parsed.valid.single.rule, 'parameter-count');
      expect(parsed.valid.single.line, 1);
    }
  });

  test('keeps one valid ignore per rule and rejects a second', () {
    final QualityIgnores parsed = _parse(
      '// quality-ignore: parameter-count — $reason\n'
      '// quality-ignore: cohesion — the groups share one state\n'
      '// quality-ignore: parameter-count — another explanation here\n',
    );

    expect(parsed.valid.map((QualityIgnore v) => v.rule), <String>[
      'parameter-count',
      'cohesion',
    ]);
    expect(parsed.issues.single.line, 3);
    expect(parsed.issues.single.message, contains('second quality-ignore'));
  });

  test('a directive in a string literal, a doc, a block or a trailing one', () {
    expect(
      _parse(
        "const String s = '// quality-ignore: parameter-count — $reason';\n"
        '/// quality-ignore: parameter-count — $reason\n'
        '/* quality-ignore: parameter-count — $reason */\n',
      ).valid,
      isEmpty,
    );
    expect(
      _parse('void f() {} // quality-ignore: parameter-count — $reason\n')
          .valid,
      isEmpty,
    );
    expect(
      _issues('void f() {} // quality-ignore: parameter-count — $reason\n'),
      <String>[
        '1 trailing `quality-ignore`; put the directive on its own line',
      ],
    );
  });

  test('ignores own-line comments that do not start with the directive', () {
    expect(
      _parse('// a note about quality-ignore somewhere\nvoid f() {}\n').issues,
      isEmpty,
    );
  });

  test('names the form for malformed directives', () {
    for (final String source in <String>[
      '// quality-ignore parameter-count — $reason\n',
      '// quality-ignore:\n',
      '// quality-ignore: parameter-count because $reason\n',
    ]) {
      expect(_issues(source), <String>[
        '1 malformed: write `// quality-ignore: <rule-id> — <reason>`',
      ], reason: source);
    }
  });

  test('flags an unknown rule and lists the known ones', () {
    final List<String> issues = _issues(
      '// quality-ignore: not-a-rule — $reason\n'
      '// quality-ignore: quality-ignore — $reason\n',
    );

    expect(issues, hasLength(2));
    expect(issues.first, startsWith('1 unknown rule `not-a-rule`; known: '));
    expect(issues.first, contains('parameter-count'));
    expect(issues.last, startsWith('2 unknown rule `quality-ignore`'));
  });

  test('flags a missing reason', () {
    for (final String source in <String>[
      '// quality-ignore: parameter-count\n',
      '// quality-ignore: parameter-count —\n',
    ]) {
      expect(
        _issues(source).single,
        startsWith('1 needs a reason: `// quality-ignore: parameter-count'),
        reason: source,
      );
    }
  });

  test('needs at least three words in the reason', () {
    expect(
      _issues('// quality-ignore: parameter-count — too hard\n').single,
      endsWith('at least 3 words says why this file is right as it is'),
    );
  });

  test('rejects placeholder reasons as whole words only', () {
    expect(
      _issues('// quality-ignore: parameter-count — TODO revisit this\n')
          .single,
      contains('placeholder'),
    );
    expect(
      _issues('// quality-ignore: parameter-count — fixme later on\n').single,
      contains('placeholder'),
    );
    expect(
      _parse('// quality-ignore: parameter-count — the todolist keeps shape\n')
          .valid,
      hasLength(1),
    );
  });

  test('rejects a reason that cites the workflow, not the code', () {
    expect(
      _issues(
        '// quality-ignore: parameter-count — the plan keeps this shape\n',
      ).single,
      contains('plan or step'),
    );
    expect(
      _parse(
        '// quality-ignore: parameter-count — the planner keeps this shape\n',
      ).valid,
      hasLength(1),
    );
  });
}
