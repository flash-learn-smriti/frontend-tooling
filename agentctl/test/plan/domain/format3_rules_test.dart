import 'package:test/test.dart';

import '../../_fixture.dart';

const String _kChain = 'docs/specs/topic/chains/01-first';
const String _kVersions =
    '\n## Versions\n\n| Package | From | To | Step |\n| --- | --- | --- | --- |\n'
    '| demo | 0.1.0 | 0.2.0 | 01-01 |\n';

final String _kPlan3 = kPlan2.replaceFirst('format: 2', 'format: 3');

void main() {
  late Fixture f;

  setUp(() async => f = await Fixture.create());
  tearDown(() => f.dispose());

  void writePlan({String table = _kVersions}) =>
      f.write('docs/specs/topic/plan.md', '$_kPlan3$table');

  void writeFirst(Map<String, String> fields) =>
      f.write('$_kChain/01-01-a.md', stepFile2(fields: fields));

  test("a format 3 plan reports a deps shape issue with its step's path "
      '(A10)', () {
    writePlan();
    writeFirst(<String, String>{
      'version': '0.2.0',
      'deps': '{add: [collection]}',
    });
    expect(
      planIssuesOf(f),
      contains(
        '$_kChain/01-01-a.md: deps: collection needs a version constraint',
      ),
    );
  });

  test('a format 3 plan reports a missing version and a missing Versions table (A13, A15)', () {
    writePlan(table: '');
    writeFirst(<String, String>{});
    expect(
      planIssuesOf(f),
      contains(
        "$_kChain/01-01-a.md: version: chain 01's first step on demo must set "
        'its version',
      ),
    );

    writeFirst(<String, String>{'version': '0.2.0'});
    expect(
      planIssuesOf(f),
      contains(
        'docs/specs/topic/plan.md: Versions: no table under ## Versions, but '
        'steps set version:',
      ),
    );
  });

  test('accepts a format 3 plan whose steps and Versions table agree '
      '(A15)', () {
    writePlan();
    writeFirst(<String, String>{
      'version': '0.2.0',
      'deps': '{add: [collection:^1.19.0]}',
      'files': '[packages/demo/lib/demo.dart, packages/demo/AGENTS.md]',
    });
    expect(planIssuesOf(f), isEmpty);
  });

  test('a format 2 plan without the keys has no new issue (A13)', () {
    expect(planIssuesOf(f), isEmpty);
  });

  test('a format 2 step with version: or deps: is told to set format: 3', () {
    writeFirst(<String, String>{
      'version': '0.2.0',
      'deps': '{add: [collection:^1.19.0]}',
    });
    expect(
      planIssuesOf(f),
      contains(
        '$_kChain/01-01-a.md: version: and deps: need format: 3 in plan.md',
      ),
    );
  });

  test("without baselines the rules read the working tree's pubspecs "
      '(A16)', () {
    writePlan();
    writeFirst(<String, String>{'version': '0.2.0'});
    expect(planIssuesOf(f), isEmpty);

    f.write(
      'packages/demo/pubspec.yaml',
      'name: demo\nversion: 0.2.0\n$kFlutterPackageDeps',
    );
    expect(planIssuesOf(f), contains(contains('not one step from 0.2.0')));
  });
}
