import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

void main() {
  const String path = 'packages/foo/lib/a.dart';

  List<String> run(String source, {String file = path}) => <String>[
    for (final LintViolation v in LintEngine(<LintRule>[
      const QualityIgnoreRule(),
    ]).run(<String, String>{file: source}))
      '${v.rule} ${v.line} ${v.message.split(';').first}',
  ];

  test('is registered with its guide and id', () {
    const LintRule rule = QualityIgnoreRule();

    expect(rule.id, 'smriti/quality-ignore');
    expect(rule.guide, 'docs/guides/code_style.md#Comments');
    expect(
      defaultLintRules().map((LintRule r) => r.id),
      contains('smriti/quality-ignore'),
    );
  });

  test('applies to every Dart file, whatever its package', () {
    const QualityIgnoreRule rule = QualityIgnoreRule();

    expect(rule.appliesTo('lib/a.dart'), isTrue);
    expect(rule.appliesTo('apps/x/lib/a.dart'), isTrue);
    expect(rule.appliesTo('ws_runner/lib/a.dart'), isTrue);
    expect(rule.appliesTo('lib/a.txt'), isFalse);
  });

  test('reports a malformed directive at its line and passes a good one', () {
    expect(
      run(
        '// quality-ignore: parameter-count — the callers share one shape\n'
        'void f() {}\n'
        '// quality-ignore: parameter-count — too hard\n',
      ),
      <String>[
        'smriti/quality-ignore 3 a reason of at least 3 words says why this file is right as it is',
      ],
    );
  });

  test('reports a directive that is trailing, not own-line', () {
    expect(
      run('void f() {} // quality-ignore: parameter-count — a reason here\n'),
      <String>['smriti/quality-ignore 1 trailing `quality-ignore`'],
    );
  });

  test('ignores directive text inside string literals', () {
    expect(
      run(
        "const String s = '// quality-ignore: nope — TODO';\n"
        'void f() {}\n',
      ),
      isEmpty,
    );
  });

  test('a violation carries the rule guide', () {
    final List<LintViolation> found =
        LintEngine(<LintRule>[const QualityIgnoreRule()]).run(<String, String>{
          path: '// quality-ignore: not-a-rule — a reason here\n',
        });

    expect(found.single.guide, 'docs/guides/code_style.md#Comments');
    expect(found.single.message, startsWith('unknown rule `not-a-rule`'));
  });
}
