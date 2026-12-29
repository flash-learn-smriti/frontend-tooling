import 'dart:io';

import 'package:test/test.dart';
import 'package:ws_runner/src/host/host_config.dart';
import 'package:ws_runner/src/lint/lint_engine.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/spacing_token_rule.dart';

import '../support/fixture_host.dart';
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
  setUpAll(kFixtureHost.applyLayout);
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
          SpacingTokenRule(
            uiConfigSource: _kConfigSource,
            className: 'UiConfig',
          ),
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
            SpacingTokenRule(
              uiConfigSource: _kConfigSource,
              className: 'UiConfig',
            ),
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
          SpacingTokenRule(
            uiConfigSource: _kConfigSource,
            className: 'UiConfig',
          ),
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
          SpacingTokenRule(
            uiConfigSource: _kConfigSource,
            className: 'UiConfig',
          ),
          'const double _gapSm = 8.0;\n',
        ),
        <int>[1],
      );
    });

    test('matches the name words case-insensitively', () {
      expect(
        _lines(
          SpacingTokenRule(
            uiConfigSource: _kConfigSource,
            className: 'UiConfig',
          ),
          'const double _KMARGIN = 8;\n',
        ),
        <int>[1],
      );
    });

    test('flags each of gap, padding, inset, spacing and margin', () {
      expect(
        _lines(
          SpacingTokenRule(
            uiConfigSource: _kConfigSource,
            className: 'UiConfig',
          ),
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
          SpacingTokenRule(
            uiConfigSource: _kConfigSource,
            className: 'UiConfig',
          ),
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
            className: 'UiConfig',
          ),
          'const double _gapX = 12;\n'
          'const double _gapY = 13;\n',
        ),
        <String>['2 _gapY = 13 duplicates UiConfig.spacingMd; use the token'],
      );
    });

    test('reads the real UiConfig spacing scale by default', () {
      final Directory host = Directory.systemTemp.createTempSync('spacing');
      addTearDown(() => host.deleteSync(recursive: true));
      File('${host.path}/${kFixtureHost.lint.uiConfig!.file}')
        ..createSync(recursive: true)
        ..writeAsStringSync(_kConfigSource);
      final HostConfig config = HostConfig.parse(
        kFixtureHostYaml,
        root: host.path,
      );
      final LintRule rule = defaultLintRules(config: config)
          .whereType<SpacingTokenRule>()
          .single;
      expect(_lines(rule, 'const double _gapLg = 16;\n'), <int>[1]);
    });

    test('reports nothing without a UiConfig source', () {
      expect(
        _lines(SpacingTokenRule(), 'const double _gapLg = 16;\n'),
        isEmpty,
      );
    });

    test('skips a private name without a spacing word', () {
      expect(
        _lines(
          SpacingTokenRule(
            uiConfigSource: _kConfigSource,
            className: 'UiConfig',
          ),
          'const double _avatarSize = 8;\n',
        ),
        isEmpty,
      );
    });

    test('skips a public const even when its value equals a token', () {
      expect(
        _lines(
          SpacingTokenRule(
            uiConfigSource: _kConfigSource,
            className: 'UiConfig',
          ),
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
          SpacingTokenRule(
            uiConfigSource: _kConfigSource,
            className: 'UiConfig',
          ),
          'const double _gapMd = UiConfig.spacingMd;\n'
          'const _gapLg = 8 * 2;\n',
        ),
        isEmpty,
      );
    });

    test('skips a value that matches no token', () {
      expect(
        _lines(
          SpacingTokenRule(
            uiConfigSource: _kConfigSource,
            className: 'UiConfig',
          ),
          'const double _gapOdd = 10;\n'
          'const _paddingSix = 6;\n',
        ),
        isEmpty,
      );
    });

    test('skips a non-const declaration', () {
      expect(
        _lines(
          SpacingTokenRule(
            uiConfigSource: _kConfigSource,
            className: 'UiConfig',
          ),
          'final double _gapMd = 12;\n'
          'double _gapLg = 16;\n',
        ),
        isEmpty,
      );
    });

    test('skips a const declared with a non-numeric type', () {
      expect(
        _lines(
          SpacingTokenRule(
            uiConfigSource: _kConfigSource,
            className: 'UiConfig',
          ),
          "const String _gapLabel = '12';\n"
          "const _marginLabel = '8';\n",
        ),
        isEmpty,
      );
    });

    test('ignores files outside UI code', () {
      expect(
        _lines(
          SpacingTokenRule(
            uiConfigSource: _kConfigSource,
            className: 'UiConfig',
          ),
          'const double _gapMd = 12;\n',
          path: 'packages/feature_x/lib/src/data/a.dart',
        ),
        isEmpty,
      );
    });

    test('covers the duplicates UiConfig phrase', () {
      expect(
        SpacingTokenRule(uiConfigSource: _kConfigSource).covers,
        contains('duplicates UiConfig'),
      );
    });

    test('reports nothing when the config has no double spacing token', () {
      expect(
        _lines(
          SpacingTokenRule(
            uiConfigSource:
                'abstract final class UiConfig {\n'
                '  static const int spacingMd = 12;\n'
                '}\n',
            className: 'UiConfig',
          ),
          'const double _gapMd = 12;\n',
        ),
        isEmpty,
      );
    });

    test('names the first token whose value is shared', () {
      expect(
        _messages(
          SpacingTokenRule(
            uiConfigSource:
                'abstract final class UiConfig {\n'
                '  static const double spacingLg = 12;\n'
                '  static const double spacingMd = 12;\n'
                '}\n',
            className: 'UiConfig',
          ),
          'const double _gapMd = 12;\n',
        ),
        <String>['1 _gapMd = 12 duplicates UiConfig.spacingLg; use the token'],
      );
    });

    test('keeps the literal source text in the message', () {
      expect(
        _messages(
          SpacingTokenRule(
            uiConfigSource: _kConfigSource,
            className: 'UiConfig',
          ),
          'const double _gapSm = 8.0;\n',
        ),
        <String>['1 _gapSm = 8.0 duplicates UiConfig.spacingSm; use the token'],
      );
    });

    test('checks each variable of a multi-variable declaration', () {
      expect(
        _messages(
          SpacingTokenRule(
            uiConfigSource: _kConfigSource,
            className: 'UiConfig',
          ),
          'const double _gapA = 4, _gapB = 5, _gapC = 12;\n',
        ),
        <String>[
          '1 _gapA = 4 duplicates UiConfig.spacingXs; use the token',
          '1 _gapC = 12 duplicates UiConfig.spacingMd; use the token',
        ],
      );
    });

    test('skips a non-static or non-const class field', () {
      expect(
        _lines(
          SpacingTokenRule(
            uiConfigSource: _kConfigSource,
            className: 'UiConfig',
          ),
          'class W {\n'
          '  const double _gapMd = 12;\n'
          '  static final double _gapLg = 16;\n'
          '}\n',
        ),
        isEmpty,
      );
    });

    test('skips a const declared with the num type', () {
      expect(
        _lines(
          SpacingTokenRule(
            uiConfigSource: _kConfigSource,
            className: 'UiConfig',
          ),
          'const num _gapMd = 12;\n',
        ),
        isEmpty,
      );
    });

    test('skips a negated literal', () {
      expect(
        _lines(
          SpacingTokenRule(
            uiConfigSource: _kConfigSource,
            className: 'UiConfig',
          ),
          'const double _gapMd = -12;\n',
        ),
        isEmpty,
      );
    });
  });
}
