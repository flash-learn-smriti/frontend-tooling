import 'package:agentctl/src/core/layout/layout_rules.dart';
import 'package:test/test.dart';

void main() {
  test('a dart file in an area folder outside domain, data and presentation is '
      'reported, directly or in another subfolder (A6)', () {
    final issues = placementIssues([
      'lib/src/plan/x.dart',
      'lib/src/plan/util/x.dart',
    ]);
    expect(issues, hasLength(2));
    expect(issues[0], startsWith('lib/src/plan/x.dart: '));
    expect(issues[1], startsWith('lib/src/plan/util/x.dart: '));
  });

  test('a folder under lib/src that is not core, an area or a legacy folder '
      'is reported once (A6)', () {
    final issues = placementIssues([
      'lib/src/stuff/a.dart',
      'lib/src/stuff/b.dart',
      'lib/src/stuff/sub/c.dart',
    ]);
    expect(issues, hasLength(1));
    expect(issues.single, startsWith('lib/src/stuff: '));
  });

  test("files under an area's domain, data and presentation pass (A7)", () {
    expect(
      placementIssues([
        'lib/src/plan/domain/x.dart',
        'lib/src/plan/data/x.dart',
        'lib/src/plan/presentation/x.dart',
        'lib/src/gates/domain/deep/er/x.dart',
      ]),
      isEmpty,
    );
  });

  test('core, legacy folders, top-level src files and lib/agentctl.dart '
      'pass (A7)', () {
    expect(
      placementIssues([
        'lib/agentctl.dart',
        'lib/src/spec.dart',
        'lib/src/core/failure.dart',
        'lib/src/core/di/injection.dart',
        'lib/src/core/layout/layout_rules.dart',
        'lib/src/commands/run.dart',
        'lib/src/orchestrator/run_chain.dart',
      ]),
      isEmpty,
    );
  });

  test('generated files are ignored (A7)', () {
    expect(
      placementIssues([
        'lib/src/plan/x.g.dart',
        'lib/src/plan/util/x.freezed.dart',
        'lib/src/stuff/x.config.dart',
      ]),
      isEmpty,
    );
  });
}
