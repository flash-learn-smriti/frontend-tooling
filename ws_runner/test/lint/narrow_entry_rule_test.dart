import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

const List<String> kBarrels = <String>[
  'package:core/core.dart',
  'package:design/design.dart',
];
const String kAppPath = 'apps/smriti/lib/a.dart';
const String kTestPath = 'packages/feature_x/test/a_test.dart';
const String kOwnCorePath = 'packages/core/lib/src/a.dart';
const String kCoreMsg =
    '1 imports package:core/core.dart, a wide barrel; import the concern library it re-exports instead';
const String kDesignMsg =
    '1 imports package:design/design.dart, a wide barrel; import the concern library it re-exports instead';

NarrowEntryRule _rule() => NarrowEntryRule(barrels: kBarrels);

void main() {
  test('passes concern libraries, other packages and relative imports', () {
    expect(
      violationLines(
        _rule(),
        "import 'package:core/errors.dart';\n"
        "import 'package:core/pure.dart';\n"
        "import 'package:design/interactions.dart';\n"
        "import 'package:storage/storage.dart';\n"
        "import 'package:core_utils/core.dart';\n"
        "import '../support/fakes.dart';\n"
        "import './harness.dart';\n",
        path: kAppPath,
      ),
      isEmpty,
    );
  });

  test('flags an import of a configured barrel', () {
    expect(
      violationMessages(
        _rule(),
        "import 'package:core/core.dart';\n",
        path: kAppPath,
      ),
      <String>[kCoreMsg],
    );
  });

  test('flags an export of a configured barrel', () {
    expect(
      violationMessages(
        _rule(),
        "export 'package:design/design.dart';\n",
        path: kAppPath,
      ),
      <String>[kDesignMsg],
    );
  });

  test('flags show and hide variants of a barrel', () {
    expect(
      violationLines(
        _rule(),
        "import 'package:core/core.dart' show Failure;\n"
        "import 'package:core/core.dart' hide Failure;\n",
        path: kAppPath,
      ),
      <int>[1, 2],
    );
  });

  test('reports each violating directive on its line', () {
    expect(
      violationLines(
        _rule(),
        "import 'package:core/errors.dart';\n"
        "import 'package:core/core.dart';\n"
        "export 'package:design/design.dart';\n",
        path: kAppPath,
      ),
      <int>[2, 3],
    );
  });

  test('flags a barrel in test and integration_test code too', () {
    expect(
      violationMessages(
        _rule(),
        "import 'package:design/design.dart';\n",
        path: kTestPath,
      ),
      <String>[kDesignMsg],
    );
    expect(
      violationMessages(
        _rule(),
        "import 'package:design/design.dart';\n",
        path: 'packages/feature_x/integration_test/app_test.dart',
      ),
      <String>[kDesignMsg],
    );
  });

  test('a package may import its own barrel', () {
    expect(
      violationLines(
        _rule(),
        "import 'package:core/core.dart';\n"
        "export 'package:core/core.dart';\n",
        path: kOwnCorePath,
      ),
      isEmpty,
    );
  });

  test('an app may import its own barrel', () {
    expect(
      violationLines(
        NarrowEntryRule(barrels: const <String>['package:smriti/smriti.dart']),
        "import 'package:smriti/smriti.dart';\n",
        path: kAppPath,
      ),
      isEmpty,
    );
  });

  test('a package still flags another package barrel', () {
    expect(
      violationMessages(
        _rule(),
        "import 'package:design/design.dart';\n",
        path: kOwnCorePath,
      ),
      <String>[kDesignMsg],
    );
  });

  test('flags nothing when no barrel is configured', () {
    expect(
      violationLines(
        NarrowEntryRule(barrels: const <String>[]),
        "import 'package:core/core.dart';\n",
        path: kAppPath,
      ),
      isEmpty,
    );
  });

  test('applies to lib, test and integration_test of apps and packages', () {
    final NarrowEntryRule r = _rule();
    expect(r.appliesTo(kAppPath), isTrue);
    expect(r.appliesTo(kTestPath), isTrue);
    expect(
      r.appliesTo('packages/feature_x/integration_test/app_test.dart'),
      isTrue,
    );
    expect(r.appliesTo('packages/feature_x/lib/src/a.dart'), isTrue);
  });

  test('skips generated Dart', () {
    final NarrowEntryRule r = _rule();
    expect(r.appliesTo('packages/feature_x/lib/src/a.g.dart'), isFalse);
    expect(r.appliesTo('packages/feature_x/lib/src/a.freezed.dart'), isFalse);
    expect(r.appliesTo('packages/feature_x/lib/src/a.config.dart'), isFalse);
  });
}
