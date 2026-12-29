import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

class _RecordingHostFiles implements HostFiles {
  final List<String> paths = <String>[];

  @override
  File file(String path) {
    paths.add(path);
    return File(path);
  }

  @override
  Directory directory(String path) {
    paths.add(path);
    return Directory(path);
  }
}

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

  group('runBoundaryReport', () {
    late Directory tmp;
    late String root;

    setUp(() {
      tmp = Directory.systemTemp.createTempSync('ws_boundary_report_');
      root = tmp.path;
    });
    tearDown(() => tmp.deleteSync(recursive: true));

    void file(String relative, String source) {
      File(p.join(root, relative))
        ..createSync(recursive: true)
        ..writeAsStringSync(source);
    }

    test('prints the header and a zero total, then returns 0, for a root with '
        'no members', () async {
      final StringBuffer out = StringBuffer();

      final int code = await runBoundaryReport(root: root, out: out);

      expect(code, 0);
      expect(
        out.toString(),
        'package                boundary    inner    other  boundary%\n'
        'total                         0        0        0       0.0%\n',
      );
    });

    test('classifies the test files of apps and packages and prints one row '
        'per member, sorted by name', () async {
      file('apps/shell/test/boundary/a_test.dart', 'void main() {}\n');
      file(
        'apps/shell/test/boundary/deep/b_test.dart',
        "import 'package:shell/src/b.dart';\n",
      );
      file(
        'packages/core/test/c_test.dart',
        "import 'package:core/src/c.dart';\n",
      );
      file('packages/core/test/nested/d_test.dart', 'void main() {}\n');
      file('packages/core/test/support/helper.dart', 'void main() {}\n');
      file('packages/core/lib/e_test.dart', 'void main() {}\n');
      Directory(p.join(root, 'packages', 'no_tests', 'lib'))
          .createSync(recursive: true);
      file('packages/README.md', 'docs\n');
      final StringBuffer out = StringBuffer();

      final int code = await runBoundaryReport(root: root, out: out);

      expect(code, 0);
      expect(
        out.toString(),
        'package                boundary    inner    other  boundary%\n'
        'core                          0        1        1       0.0%\n'
        'shell                         2        0        0     100.0%\n'
        'total                         2        1        1      50.0%\n',
      );
    });

    test('reads the member test dirs through the injected HostFiles', () async {
      file('packages/core/test/a_test.dart', 'void main() {}\n');
      final _RecordingHostFiles recorder = _RecordingHostFiles();
      final StringBuffer out = StringBuffer();

      final int code = await runBoundaryReport(
        root: root,
        out: out,
        files: recorder,
      );

      expect(code, 0);
      expect(recorder.paths, contains(p.join(root, 'packages')));
      expect(
        recorder.paths,
        contains(p.join(root, 'packages', 'core', 'test')),
      );
    });
  });
}
