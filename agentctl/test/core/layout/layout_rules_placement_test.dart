import 'package:agentctl/src/core/layout/layout_rules.dart';
import 'package:test/test.dart';

void main() {
  test('a dart file in an area folder outside its layers is reported, even in a subfolder (A6)', () {
    final List<String> issues = placementIssues(<String>[
      'lib/src/plan/x.dart',
      'lib/src/plan/util/x.dart',
    ]);
    expect(issues, hasLength(2));
    expect(issues[0], startsWith('lib/src/plan/x.dart: '));
    expect(issues[1], startsWith('lib/src/plan/util/x.dart: '));
  });

  test('a folder under lib/src that is not core or an area '
      'is reported once (A6)', () {
    final List<String> issues = placementIssues(<String>[
      'lib/src/stuff/a.dart',
      'lib/src/stuff/b.dart',
      'lib/src/stuff/sub/c.dart',
    ]);
    expect(issues, hasLength(1));
    expect(issues.single, startsWith('lib/src/stuff: '));
    expect(issues.single, endsWith('not core or an area'));
  });

  test("files under an area's domain, data and presentation pass (A7)", () {
    expect(
      placementIssues(<String>[
        'lib/src/plan/domain/x.dart',
        'lib/src/plan/data/x.dart',
        'lib/src/plan/presentation/x.dart',
        'lib/src/gates/domain/deep/er/x.dart',
      ]),
      isEmpty,
    );
  });

  test('core and lib/agentctl.dart pass (A7)', () {
    expect(
      placementIssues(<String>[
        'lib/agentctl.dart',
        'lib/src/core/failure.dart',
        'lib/src/core/di/injection.dart',
        'lib/src/core/layout/layout_rules.dart',
      ]),
      isEmpty,
    );
  });

  test('a top-level src file and the commands and orchestrator folders '
      'are reported (A2)', () {
    expect(
      placementIssues(<String>[
        'lib/src/spec.dart',
        'lib/src/commands/run.dart',
        'lib/src/orchestrator/run_chain.dart',
      ]),
      <String>[
        'lib/src/spec.dart: not in core or an area',
        'lib/src/commands: not core or an area',
        'lib/src/orchestrator: not core or an area',
      ],
    );
  });

  test('generated files are ignored (A7)', () {
    expect(
      placementIssues(<String>[
        'lib/src/plan/x.g.dart',
        'lib/src/plan/util/x.freezed.dart',
        'lib/src/stuff/x.config.dart',
      ]),
      isEmpty,
    );
  });
}
