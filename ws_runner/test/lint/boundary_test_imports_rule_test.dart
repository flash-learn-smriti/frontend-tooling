import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

const String kBoundaryPath =
    'packages/feature_x/test/boundary/deck_flow_test.dart';
const String kAppPath = 'apps/smriti/test/boundary/launch_test.dart';
const String kOutsidePath = 'packages/feature_x/test/presentation/a_test.dart';
const String kSrcMessage =
    'imports package:feature_x/src/…; a boundary test reaches feature_x only through its public libraries';
const String kLeaveMessage =
    'relative import leaves test/boundary/; move the helper under test/boundary/';

void main() {
  test('passes the barrel, di, l10n, other packages and relative helpers', () {
    expect(
      violationLines(
        const BoundaryTestImportsRule(),
        "import 'package:feature_x/feature_x.dart';\n"
        "import 'package:feature_x/di/configure_dependencies.dart';\n"
        "import 'package:feature_x/l10n/x_localizations.dart';\n"
        "import 'package:core/core.dart';\n"
        "import 'package:storage/src/x.dart';\n"
        "import 'support/fakes.dart';\n"
        "import 'deck/harness.dart';\n"
        "import './harness.dart';\n",
        path: kBoundaryPath,
      ),
      isEmpty,
    );
  });

  test('flags an import of the own package src', () {
    expect(
      violationMessages(
        const BoundaryTestImportsRule(),
        "import 'package:feature_x/src/domain/a.dart';\n",
        path: kBoundaryPath,
      ),
      <String>['1 $kSrcMessage'],
    );
  });

  test('flags an export of the own package src', () {
    expect(
      violationMessages(
        const BoundaryTestImportsRule(),
        "export 'package:feature_x/src/domain/a.dart';\n",
        path: kBoundaryPath,
      ),
      <String>['1 $kSrcMessage'],
    );
  });

  test('flags a relative import that leaves test/boundary', () {
    expect(
      violationMessages(
        const BoundaryTestImportsRule(),
        "import '../support/fakes.dart';\n",
        path: kBoundaryPath,
      ),
      <String>['1 $kLeaveMessage'],
    );
  });

  test('passes a relative import that stays inside test/boundary', () {
    expect(
      violationLines(
        const BoundaryTestImportsRule(),
        "import '../support/fakes.dart';\n",
        path: 'packages/feature_x/test/boundary/deck/flow_test.dart',
      ),
      isEmpty,
    );
  });

  test('flags a relative import from a nested file that leaves it', () {
    expect(
      violationMessages(
        const BoundaryTestImportsRule(),
        "import '../../support/fakes.dart';\n",
        path: 'packages/feature_x/test/boundary/deck/flow_test.dart',
      ),
      <String>['1 $kLeaveMessage'],
    );
  });

  test('flags a relative import reaching into lib', () {
    expect(
      violationMessages(
        const BoundaryTestImportsRule(),
        "import '../../lib/src/a.dart';\n",
        path: kBoundaryPath,
      ),
      <String>['1 $kLeaveMessage'],
    );
  });

  test('reports each violating directive on its line', () {
    expect(
      violationLines(
        const BoundaryTestImportsRule(),
        "import 'package:feature_x/feature_x.dart';\n"
        "import 'package:feature_x/src/a.dart';\n"
        "import '../support/fakes.dart';\n",
        path: kBoundaryPath,
      ),
      <int>[2, 3],
    );
  });

  test('checks apps the same way', () {
    expect(
      violationMessages(
        const BoundaryTestImportsRule(),
        "import 'package:smriti/src/app.dart';\n",
        path: kAppPath,
      ),
      <String>[
        '1 imports package:smriti/src/…; a boundary test reaches smriti only through its public libraries',
      ],
    );
  });

  test('ignores tests outside test/boundary', () {
    expect(
      violationLines(
        const BoundaryTestImportsRule(),
        "import 'package:feature_x/src/a.dart';\n",
        path: kOutsidePath,
      ),
      isEmpty,
    );
  });
}
