import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  test('flags an import and an export of another package src/ library', () {
    expect(
      violationMessages(
        const TestSrcImportsRule(),
        "import 'package:storage/src/a.dart';\n"
        "export 'package:dio/src/b.dart';\n",
      ),
      <String>[
        "1 imports package:storage/src/; use storage's public library (narrow it with `show`)",
        "2 imports package:dio/src/; use dio's public library (narrow it with `show`)",
      ],
    );
  });

  test(
    "allows the package's own src/ and other packages' public libraries",
    () {
      expect(
        violationLines(
          const TestSrcImportsRule(),
          "import 'package:foo/src/a.dart';\n"
          "import 'package:storage/storage.dart';\n"
          "import '../src/b.dart';\n",
        ),
        isEmpty,
      );
    },
  );

  test('reads the own package from an apps/ or tool/ path', () {
    expect(
      violationLines(
        const TestSrcImportsRule(),
        "import 'package:smriti/src/a.dart';\n",
        path: 'apps/smriti/test/a_test.dart',
      ),
      isEmpty,
    );
    expect(
      violationLines(
        const TestSrcImportsRule(),
        "import 'package:smriti/src/a.dart';\n",
        path: 'tool/agentctl/test/a_test.dart',
      ),
      <int>[1],
    );
  });
}
