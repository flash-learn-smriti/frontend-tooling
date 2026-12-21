import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import '../support/fixture_host.dart';

const String _kApp = 'apps/smriti/lib/app/smriti_app.dart';

String _app(List<String> delegates) =>
    'final List<Object> d = <Object>[\n${delegates.map((String d) => '  $d,').join('\n')}\n];\n';

List<String> _run(Map<String, String> sources) => <String>[
  for (final LintViolation v in LintEngine(<LintRule>[
    L10nDelegatesRule(appFile: 'apps/smriti/lib/app/smriti_app.dart'),
  ]).run(sources))
    '${v.path}:${v.line} ${v.message}',
];

void main() {
  setUpAll(kFixtureHost.applyLayout);
  group('L10nDelegatesRule', () {
    test('has its id and guide', () {
      final L10nDelegatesRule rule = L10nDelegatesRule(
        appFile: 'apps/smriti/lib/app/smriti_app.dart',
      );
      expect(rule.id, 'smriti/l10n-delegates');
      expect(rule.guide, 'docs/guides/localization.md#Lint rules');
      expect(rule.crossFile, isTrue);
    });

    test('flags a custom output class whose delegate is not registered', () {
      expect(
        _run(<String, String>{
          'packages/a/l10n.yaml':
              'arb-dir: lib/l10n\noutput-class: DeckLocalizations\n',
          _kApp: _app(<String>['AppLocalizations.delegate']),
        }),
        <String>[
          'packages/a/l10n.yaml:2 DeckLocalizations.delegate is not registered in apps/smriti/lib/app/smriti_app.dart',
        ],
      );
    });

    test('reports the output-class line wherever it is', () {
      expect(
        _run(<String, String>{
          'packages/a/l10n.yaml': 'arb-dir: lib/l10n\ntemplate-arb-file: a_en.arb\n\noutput-class: XLocalizations\n',
          _kApp: _app(<String>[]),
        }),
        <String>[
          'packages/a/l10n.yaml:4 XLocalizations.delegate is not registered in apps/smriti/lib/app/smriti_app.dart',
        ],
      );
    });

    test('defaults to AppLocalizations and reports line 1 when absent', () {
      expect(
        _run(<String, String>{
          'packages/a/l10n.yaml': 'arb-dir: lib/l10n\n',
          _kApp: _app(<String>['DeckLocalizations.delegate']),
        }),
        <String>[
          'packages/a/l10n.yaml:1 AppLocalizations.delegate is not registered in apps/smriti/lib/app/smriti_app.dart',
        ],
      );
    });

    test('passes when the default AppLocalizations delegate is registered', () {
      expect(
        _run(<String, String>{
          'packages/a/l10n.yaml': 'arb-dir: lib/l10n\n',
          _kApp: _app(<String>['AppLocalizations.delegate']),
        }),
        isEmpty,
      );
    });

    test('passes when the custom delegate is registered', () {
      expect(
        _run(<String, String>{
          'packages/a/l10n.yaml': 'output-class: DeckLocalizations\n',
          _kApp: _app(<String>['DeckLocalizations.delegate']),
        }),
        isEmpty,
      );
    });

    test('does not match a longer class name ending in the output class', () {
      expect(
        _run(<String, String>{
          'packages/a/l10n.yaml': 'output-class: AppLocalizations\n',
          _kApp: _app(<String>['MyAppLocalizations.delegate']),
        }),
        hasLength(1),
      );
    });

    test('does not match a different member of the output class', () {
      expect(
        _run(<String, String>{
          'packages/a/l10n.yaml': 'output-class: DeckLocalizations\n',
          _kApp: 'final x = DeckLocalizations.supportedLocales;\n',
        }),
        hasLength(1),
      );
    });

    test('flags only the unregistered ones among several l10n.yaml files', () {
      expect(
        _run(<String, String>{
          'packages/a/l10n.yaml': 'output-class: ALocalizations\n',
          'packages/b/l10n.yaml': 'output-class: BLocalizations\n',
          'packages/c/l10n.yaml': 'output-class: CLocalizations\n',
          _kApp: _app(<String>[
            'ALocalizations.delegate',
            'CLocalizations.delegate',
          ]),
        }),
        <String>[
          'packages/b/l10n.yaml:1 BLocalizations.delegate is not registered in apps/smriti/lib/app/smriti_app.dart',
        ],
      );
    });

    test('checks the app package l10n.yaml too', () {
      expect(
        _run(<String, String>{
          'apps/smriti/l10n.yaml': 'output-class: SmritiLocalizations\n',
          _kApp: _app(<String>[]),
        }),
        <String>[
          'apps/smriti/l10n.yaml:1 SmritiLocalizations.delegate is not registered in apps/smriti/lib/app/smriti_app.dart',
        ],
      );
    });

    test('reports nothing when smriti_app.dart is not in the sources', () {
      expect(
        _run(<String, String>{
          'packages/a/l10n.yaml': 'output-class: ALocalizations\n',
          'apps/smriti/lib/app/other.dart':
              'final x = ALocalizations.delegate;\n',
        }),
        isEmpty,
      );
    });

    test('skips an invalid yaml file silently', () {
      expect(
        _run(<String, String>{
          'packages/a/l10n.yaml': 'output-class: [unclosed\n  : : :\n',
          _kApp: _app(<String>[]),
        }),
        isEmpty,
      );
    });

    test('ignores yaml files not named l10n.yaml', () {
      expect(
        _run(<String, String>{
          'packages/a/other.yaml': 'output-class: ALocalizations\n',
          'packages/a/l10n.yml': 'output-class: ALocalizations\n',
          _kApp: _app(<String>[]),
        }),
        isEmpty,
      );
    });

    test('reports nothing when there is no l10n.yaml', () {
      expect(_run(<String, String>{_kApp: _app(<String>[])}), isEmpty);
    });
  });

  group('pinned behaviour', () {
    test('a dart target reports nothing', () {
      expect(
        _run(<String, String>{
          _kApp: _app(<String>[]),
          'packages/a/lib/a.dart': 'class A {}\n',
        }),
        isEmpty,
      );
    });

    test('reports at the output-class line after other keys', () {
      expect(
        _run(<String, String>{
          'packages/a/l10n.yaml':
              'arb-dir: lib/l10n\n\noutput-class : DeckLocalizations\n',
          _kApp: _app(<String>['AppLocalizations.delegate']),
        }),
        <String>[
          'packages/a/l10n.yaml:3 DeckLocalizations.delegate is not registered in $_kApp',
        ],
      );
    });
  });

  group('gating hooks (need LintRule.reportsOn)', () {
    test('reportsOn is true only for an l10n.yaml basename', () {
      final L10nDelegatesRule r = L10nDelegatesRule(
        appFile: 'apps/smriti/lib/app/smriti_app.dart',
      );
      expect(r.reportsOn('packages/a/l10n.yaml'), isTrue);
      expect(r.reportsOn('l10n.yaml'), isTrue);
      expect(r.reportsOn('packages/a/lib/a.dart'), isFalse);
      expect(r.reportsOn('packages/a/pubspec.yaml'), isFalse);
    });

    test('a dart target does not read the workspace', () {
      int calls = 0;
      LintEngine(<LintRule>[
        L10nDelegatesRule(appFile: 'apps/smriti/lib/app/smriti_app.dart'),
      ]).run(
        <String, String>{'packages/a/lib/a.dart': 'class A {}\n'},
        workspace: () {
          calls++;
          return <String, String>{};
        },
      );
      expect(calls, 0);
    });
  });
}
