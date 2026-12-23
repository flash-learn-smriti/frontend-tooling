import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

const String kCountsBoundaryInnerOther =
    'counts boundary, inner and other tests per package';
const String kBoundaryWinsOverSrc =
    'counts a boundary test as boundary even when it imports src';
const String kIgnoresNonTests =
    'ignores non-test files, support files and integration tests';
const String kDoubleQuotedSrc = 'reads double-quoted src imports as inner';
const String kSortsByName = 'sorts packages by name';
const String kFormatsTable = 'formats a table with a total line';
const String kFormatsEmpty = 'formats an empty report';

void main() {
  group('boundaryRatios', () {
    test(kCountsBoundaryInnerOther, () {
      final List<BoundaryRatio> ratios = boundaryRatios(<String, String>{
        'packages/core/test/boundary/a_test.dart':
            "import 'package:core/core.dart';\n",
        'packages/core/test/b_test.dart': "import 'package:core/src/b.dart';\n",
        'packages/core/test/c_test.dart': 'void main() {}\n',
        'packages/feature_deck/test/boundary/d_test.dart':
            "import 'package:feature_deck/feature_deck.dart';\n",
        'packages/feature_deck/test/e_test.dart':
            "import 'package:flutter/material.dart';\n",
        'apps/shell/test/f_test.dart': "import 'package:shell/src/f.dart';\n",
      });

      expect(ratios, <BoundaryRatio>[
        const BoundaryRatio(package: 'core', boundary: 1, inner: 1, other: 1),
        const BoundaryRatio(
          package: 'feature_deck',
          boundary: 1,
          inner: 0,
          other: 1,
        ),
        const BoundaryRatio(package: 'shell', boundary: 0, inner: 1, other: 0),
      ]);
    });

    test(kBoundaryWinsOverSrc, () {
      final List<BoundaryRatio> ratios = boundaryRatios(<String, String>{
        'packages/core/test/boundary/x_test.dart':
            "import 'package:core/src/x.dart';\n",
      });

      expect(ratios, <BoundaryRatio>[
        const BoundaryRatio(package: 'core', boundary: 1, inner: 0, other: 0),
      ]);
    });

    test(kIgnoresNonTests, () {
      final List<BoundaryRatio> ratios = boundaryRatios(<String, String>{
        'packages/core/lib/core.dart': "import 'package:core/src/a.dart';\n",
        'packages/core/test/support/helper.dart':
            "import 'package:core/src/a.dart';\n",
        'packages/core/integration_test/app_test.dart':
            "import 'package:core/src/a.dart';\n",
        'packages/core/test/a_test.dart': 'void main() {}\n',
        'packages/core/README.md': 'docs\n',
      });

      expect(ratios, <BoundaryRatio>[
        const BoundaryRatio(package: 'core', boundary: 0, inner: 0, other: 1),
      ]);
    });

    test(kDoubleQuotedSrc, () {
      final List<BoundaryRatio> ratios = boundaryRatios(<String, String>{
        'packages/core/test/a_test.dart': 'import "package:core/src/a.dart";\n',
      });

      expect(ratios, <BoundaryRatio>[
        const BoundaryRatio(package: 'core', boundary: 0, inner: 1, other: 0),
      ]);
    });

    test(kSortsByName, () {
      final List<BoundaryRatio> ratios = boundaryRatios(<String, String>{
        'packages/zeta/test/a_test.dart': 'void main() {}\n',
        'apps/alpha/test/a_test.dart': 'void main() {}\n',
        'packages/mid/test/a_test.dart': 'void main() {}\n',
      });

      expect(ratios.map((BoundaryRatio r) => r.package).toList(), <String>[
        'alpha',
        'mid',
        'zeta',
      ]);
    });
  });

  group('formatBoundaryRatios', () {
    test(kFormatsTable, () {
      final String report = formatBoundaryRatios(const <BoundaryRatio>[
        BoundaryRatio(package: 'core', boundary: 0, inner: 3, other: 1),
        BoundaryRatio(package: 'feature_deck', boundary: 2, inner: 6, other: 0),
      ]);

      expect(
        report,
        <String>[
          'package                boundary    inner    other  boundary%',
          'core                          0        3        1       0.0%',
          'feature_deck                  2        6        0      25.0%',
          'total                         2        9        1      16.7%',
        ].join('\n'),
      );
    });

    test(kFormatsEmpty, () {
      final String report = formatBoundaryRatios(const <BoundaryRatio>[]);

      expect(
        report,
        <String>[
          'package                boundary    inner    other  boundary%',
          'total                         0        0        0       0.0%',
        ].join('\n'),
      );
    });
  });
}
