import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

void main() {
  const String guide = '(docs/guides/code_style.md#Enforced by the analyzer)';

  List<String> violations(Map<String, String> sources) => <String>[
    for (final LintViolation v in LintEngine(<LintRule>[
      AnalysisIncludeRule(),
    ]).run(sources))
      '$v',
  ];

  test('passes a member that includes the root config and adds to it', () {
    expect(
      violations(<String, String>{
        'packages/foo/analysis_options.yaml':
            'analyzer:\n  exclude:\n    - build/**\n'
            'include: ../../analysis_options.yaml\n',
        'tool/bar/analysis_options.yaml':
            'include: ../../analysis_options.yaml\n',
      }),
      isEmpty,
    );
  });

  test('flags a member that includes flutter_lints directly, at the include line', () {
    expect(
      violations(<String, String>{
        'packages/foo/analysis_options.yaml':
            'analyzer:\n  exclude:\n    - build/**\n'
            'include: package:flutter_lints/flutter.yaml\n',
      }),
      <String>[
        'packages/foo/analysis_options.yaml:4 smriti/analysis-include: includes `package:flutter_lints/flutter.yaml`; include only the root config: `include: ../../analysis_options.yaml` $guide',
      ],
    );
  });

  test('flags a list include that adds another file to the root config', () {
    expect(
      violations(<String, String>{
        'tool/bar/analysis_options.yaml':
            'include:\n  - ../../analysis_options.yaml\n'
            '  - package:lints/recommended.yaml\n',
      }),
      <String>[
        'tool/bar/analysis_options.yaml:1 smriti/analysis-include: includes `package:lints/recommended.yaml`; include only the root config: `include: ../../analysis_options.yaml` $guide',
      ],
    );
  });

  test('flags a member with no include', () {
    expect(
      violations(<String, String>{
        'apps/smriti/analysis_options.yaml': 'analyzer:\n  exclude: []\n',
      }),
      <String>[
        'apps/smriti/analysis_options.yaml:1 smriti/analysis-include: add `include: ../../analysis_options.yaml` to apply the root rules $guide',
      ],
    );
  });

  test(
    "applies to members' analysis_options.yaml only, not the root or Dart",
    () {
      final AnalysisIncludeRule r = AnalysisIncludeRule();
      expect(r.id, 'smriti/analysis-include');
      expect(r.appliesTo('packages/foo/analysis_options.yaml'), isTrue);
      expect(r.appliesTo('analysis_options.yaml'), isFalse);
      expect(r.appliesTo('packages/foo/lib/a.dart'), isFalse);
    },
  );

  test('isLintSource takes Dart, ARB and the structure files', () {
    expect(isLintSource('packages/foo/analysis_options.yaml'), isTrue);
    expect(isLintSource('packages/foo/lib/a.g.dart'), isFalse);
    expect(isLintSource('packages/foo/lib/a.dart'), isTrue);
    expect(isLintSource('packages/foo/pubspec.yaml'), isTrue);
    expect(isLintSource('packages/foo/README.md'), isFalse);
  });
}
