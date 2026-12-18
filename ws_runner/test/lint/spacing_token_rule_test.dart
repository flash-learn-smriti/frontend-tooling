import 'package:test/test.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/spacing_token_rule.dart';

import 'support/run_rule.dart';

const String kUiPath = 'packages/feature_x/lib/src/presentation/widgets/a.dart';

const String _kConfigSource =
    'abstract final class UiConfig {\n'
    '  static const double spacing2xs = 2;\n'
    '  static const double spacingXs = 4;\n'
    '  static const double spacingSm = 8;\n'
    '  static const double spacingMd = 12;\n'
    '  static const double spacingLg = 16;\n'
    '  static const double spacingXl = 24;\n'
    '  static const double spacing2xl = 32;\n'
    '  static const double spacing3xl = 48;\n'
    '}\n';

List<String> _messages(LintRule rule, String source, {String? path}) =>
    violationMessages(rule, source, path: path ?? kUiPath);

List<int> _lines(LintRule rule, String source, {String? path}) =>
    violationLines(rule, source, path: path ?? kUiPath);

void main() {
  group('SpacingTokenRule', () {
    test('has the spacing-token id and the design system lint guide', () {
      final SpacingTokenRule rule = SpacingTokenRule(
        uiConfigSource: _kConfigSource,
      );
      expect(rule.id, 'smriti/spacing-token');
      expect(rule.guide, 'docs/guides/design_system.md#Lint rules');
      expect(rule.covers, contains('smriti/spacing-token'));
    });

    test('applies to the same UI files as the hard-coded rules', () {
      final SpacingTokenRule rule = SpacingTokenRule(
        uiConfigSource: _kConfigSource,
      );
      expect(rule.appliesTo(kUiPath), isTrue);
      expect(
        rule.appliesTo('packages/design/lib/src/widgets/b/c.dart'),
        isTrue,
      );
      expect(
        rule.appliesTo('packages/design/lib/src/theme/app_theme.dart'),
        isFalse,
      );
      expect(rule.appliesTo('packages/feature_x/lib/src/data/a.dart'), isFalse);
    });

    test('flags a private top-level const gap equal to a token', () {
      expect(
        _messages(
          SpacingTokenRule(uiConfigSource: _kConfigSource),
          'const double _gapMd = 12;\n',
        ),
        <String>['1 _gapMd = 12 duplicates UiConfig.spacingMd; use the token'],
      );
    });

    test(
      'flags a private const whose type is inferred from an int literal',
      () {
        expect(
          _messages(
            SpacingTokenRule(uiConfigSource: _kConfigSource),
            'const _paddingLg = 16;\n',
          ),
          <String>[
            '1 _paddingLg = 16 duplicates UiConfig.spacingLg; use the token',
          ],
        );
      },
    );

    test('flags a private static const field of a class', () {
      expect(
        _lines(
          SpacingTokenRule(uiConfigSource: _kConfigSource),
          'class W {\n'
          '  static const double _insetXs = 4;\n'
          '}\n',
        ),
        <int>[2],
      );
    });

    test('flags a double literal equal to a token', () {
      expect(
        _lines(
          SpacingTokenRule(uiConfigSource: _kConfigSource),
          'const double _gapSm = 8.0;\n',
        ),
        <int>[1],
      );
    });

    test('matches the name words case-insensitively', () {
      expect(
        _lines(
          SpacingTokenRule(uiConfigSource: _kConfigSource),
          'const double _KMARGIN = 8;\n',
        ),
        <int>[1],
      );
    });

    test('flags each of gap, padding, inset, spacing and margin', () {
      expect(
        _lines(
          SpacingTokenRule(uiConfigSource: _kConfigSource),
          'const double _gap = 2;\n'
          'const double _padding = 4;\n'
          'const double _inset = 8;\n'
          'const double _spacing = 12;\n'
          'const double _margin = 16;\n',
        ),
        <int>[1, 2, 3, 4, 5],
      );
    });

    test('flags a value equal to each spacing token', () {
      expect(
        _lines(
          SpacingTokenRule(uiConfigSource: _kConfigSource),
          'const double _gapA = 2;\n'
          'const double _gapB = 4;\n'
          'const double _gapC = 8;\n'
          'const double _gapD = 12;\n'
          'const double _gapE = 16;\n'
          'const double _gapF = 24;\n'
          'const double _gapG = 32;\n'
          'const double _gapH = 48;\n',
        ),
        <int>[1, 2, 3, 4, 5, 6, 7, 8],
      );
    });

    test('uses the tokens from the injected UiConfig source', () {
      expect(
        _messages(
          SpacingTokenRule(
            uiConfigSource:
                'abstract final class UiConfig {\n'
                '  static const double spacingMd = 13;\n'
                '}\n',
          ),
          'const double _gapX = 12;\n'
          'const double _gapY = 13;\n',
        ),
        <String>['2 _gapY = 13 duplicates UiConfig.spacingMd; use the token'],
      );
    });

    test('reads the real UiConfig spacing scale by default', () {
      expect(_lines(SpacingTokenRule(), 'const double _gapLg = 16;\n'), <int>[
        1,
      ]);
    });

    test('skips a private name without a spacing word', () {
      expect(
        _lines(
          SpacingTokenRule(uiConfigSource: _kConfigSource),
          'const double _avatarSize = 8;\n',
        ),
        isEmpty,
      );
    });

    test('skips a public const even when its value equals a token', () {
      expect(
        _lines(
          SpacingTokenRule(uiConfigSource: _kConfigSource),
          'const double gapMd = 12;\n'
          'class W {\n'
          '  static const double paddingLg = 16;\n'
          '}\n',
        ),
        isEmpty,
      );
    });

    test('skips a const whose initializer is not a numeric literal', () {
      expect(
        _lines(
          SpacingTokenRule(uiConfigSource: _kConfigSource),
          'const double _gapMd = UiConfig.spacingMd;\n'
          'const _gapLg = 8 * 2;\n',
        ),
        isEmpty,
      );
    });

    test('skips a value that matches no token', () {
      expect(
        _lines(
          SpacingTokenRule(uiConfigSource: _kConfigSource),
          'const double _gapOdd = 10;\n'
          'const _paddingSix = 6;\n',
        ),
        isEmpty,
      );
    });

    test('skips a non-const declaration', () {
      expect(
        _lines(
          SpacingTokenRule(uiConfigSource: _kConfigSource),
          'final double _gapMd = 12;\n'
          'double _gapLg = 16;\n',
        ),
        isEmpty,
      );
    });

    test('skips a const declared with a non-numeric type', () {
      expect(
        _lines(
          SpacingTokenRule(uiConfigSource: _kConfigSource),
          "const String _gapLabel = '12';\n"
          "const _marginLabel = '8';\n",
        ),
        isEmpty,
      );
    });

    test('ignores files outside UI code', () {
      expect(
        _lines(
          SpacingTokenRule(uiConfigSource: _kConfigSource),
          'const double _gapMd = 12;\n',
          path: 'packages/feature_x/lib/src/data/a.dart',
        ),
        isEmpty,
      );
    });
  });
}
