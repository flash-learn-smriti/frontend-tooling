import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

const String kConfig = 'packages/foo/test/flutter_test_config.dart';
const String kTest = 'packages/foo/test/a_test.dart';

const String kTestSource = '''
void main() {
  test('x', () {
    verifyNever(() => bus.add(any()));
  });
}
''';

const String kConfigSource = '''
void main() {
  registerFallbackValue(ThemeMode.dark);
}
''';

FallbackCoverageRule _rule({
  List<FallbackHit> missing = const <FallbackHit>[],
  List<FallbackHit> dead = const <FallbackHit>[],
}) => FallbackCoverageRule(analyze: (_) => (missing: missing, dead: dead));

void main() {
  test('an unregistered type matched by any() is an error naming the type', () {
    final List<LintViolation> v = LintEngine(<LintRule>[
      _rule(
        missing: <FallbackHit>[(type: 'AnalyticsEvent', path: kTest, line: 3)],
      ),
    ]).run(<String, String>{kTest: kTestSource, kConfig: kConfigSource});
    expect(v, hasLength(1));
    expect(v.single.line, 3);
    expect(v.single.path, kTest);
    expect(v.single.severity, LintSeverity.error);
    expect(v.single.message, contains('AnalyticsEvent'));
    expect(v.single.message, contains('registerFallbackValue'));
    expect(v.single.message, contains('flutter_test_config.dart'));
  });

  test('a registration no matcher uses is a warning naming the type', () {
    final List<LintViolation> v = LintEngine(<LintRule>[
      _rule(dead: <FallbackHit>[(type: 'ThemeMode', path: kConfig, line: 2)]),
    ]).run(<String, String>{kTest: kTestSource, kConfig: kConfigSource});
    expect(v, hasLength(1));
    expect(v.single.line, 2);
    expect(v.single.path, kConfig);
    expect(v.single.severity, LintSeverity.warning);
    expect(v.single.message, contains('ThemeMode'));
  });

  test('reports an error and a warning together for one run', () {
    final List<LintViolation> v = LintEngine(<LintRule>[
      _rule(
        missing: <FallbackHit>[(type: 'AnalyticsEvent', path: kTest, line: 3)],
        dead: <FallbackHit>[(type: 'ThemeMode', path: kConfig, line: 2)],
      ),
    ]).run(<String, String>{kTest: kTestSource, kConfig: kConfigSource});
    expect(
      v.where((LintViolation x) => x.severity == LintSeverity.error),
      hasLength(1),
    );
    expect(
      v.where((LintViolation x) => x.severity == LintSeverity.warning),
      hasLength(1),
    );
  });

  test('reports nothing when every match is registered and every registration '
      'is used', () {
    expect(
      LintEngine(<LintRule>[_rule()])
          .run(<String, String>{kTest: kTestSource, kConfig: kConfigSource}),
      isEmpty,
    );
  });

  test('reports a finding only when checking the file it names', () {
    final List<LintViolation> v = LintEngine(<LintRule>[
      _rule(
        missing: <FallbackHit>[(type: 'AnalyticsEvent', path: kTest, line: 3)],
      ),
    ]).run(<String, String>{kConfig: kConfigSource});
    expect(v, isEmpty);
  });

  test('applies to test sources only', () {
    final FallbackCoverageRule r = _rule();
    expect(r.appliesTo(kTest), isTrue);
    expect(r.appliesTo(kConfig), isTrue);
    expect(r.appliesTo('packages/foo/lib/a.dart'), isFalse);
  });

  test(
    'is named smriti/fallback-coverage and reports testing.md#Lint rules',
    () {
      final FallbackCoverageRule r = _rule();
      expect(r.id, 'smriti/fallback-coverage');
      expect(r.guide, 'docs/guides/testing.md#Lint rules');
    },
  );

  test('is one of the default lint rules', () {
    expect(<String>[
      for (final LintRule r in defaultLintRules()) r.id,
    ], contains('smriti/fallback-coverage'));
  });
}
