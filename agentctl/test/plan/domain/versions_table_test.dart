import 'package:agentctl/src/plan/domain/entities/package_baseline.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/versions_table.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';

String _planMd(List<String> rows) =>
    '# Plan\n\n## Decisions\n\n| # | Topic |\n| --- | --- |\n| D1 | x |\n\n'
    '## Versions\n\n| Package | From | To | Step |\n| --- | --- | --- | --- |\n'
    '${rows.join('\n')}\n';

const String _kNoTable = '# Plan\n\n## Decisions\n\nnone\n';
const String _kPrefix = 'docs/specs/topic/plan.md: ';
const String _kOrphanRow =
    'docs/specs/topic/plan.md: Versions: row demo 0.2.0 → 0.3.0 (03-01) matches '
    "no step's version:";

void main() {
  final Map<String, PackageBaseline> demo = <String, PackageBaseline>{
    'demo': baselineAt('0.1.0'),
  };
  final Plan twoChains = planOf(<List<Step>>[
    <Step>[planStep(1, 1, 'demo', version: '0.2.0')],
    <Step>[planStep(2, 1, 'demo', version: '0.3.0')],
  ]);

  group('versions table', () {
    test('versionRows reads package, from, to and step without backticks '
        '(A15)', () {
      final List<VersionRow>? rows = versionRows(
        _planMd(<String>[
          '| demo | 0.1.0 | 0.2.0 | 01-01 |',
          '| `demo` | `0.2.0` | `0.3.0` | `02-01` |',
        ]),
      );
      expect(rows, <({String from, String package, String step, String to})>[
        (package: 'demo', from: '0.1.0', to: '0.2.0', step: '01-01'),
        (package: 'demo', from: '0.2.0', to: '0.3.0', step: '02-01'),
      ]);
      expect(versionRows(_kNoTable), isNull);
    });

    test("accepts a table that matches every step's version: (A15)", () {
      final List<String> issues = versionsTableIssues(
        twoChains,
        _planMd(<String>[
          '| demo | 0.1.0 | 0.2.0 | 01-01 |',
          '| `demo` | `0.2.0` | `0.3.0` | `02-01` |',
        ]),
        demo,
      );
      expect(issues, isEmpty);
    });

    test('reports a step version without a row and a row without a step '
        '(A15)', () {
      final List<String> issues = versionsTableIssues(
        twoChains,
        _planMd(<String>[
          '| demo | 0.1.0 | 0.2.0 | 01-01 |',
          '| demo | 0.2.0 | 0.3.0 | 03-01 |',
        ]),
        demo,
      );
      expect(
        issues,
        contains(
          contains(
            '${_kPrefix}Versions: 02-01 sets demo 0.3.0 but no row says so',
          ),
        ),
      );
      expect(
        issues,
        contains(
          contains(
            '${_kPrefix}Versions: row demo 0.2.0 → 0.3.0 (03-01) matches no '
            "step's version:",
          ),
        ),
      );
    });

    test("reports a row whose To differs from its step's version: (A15)", () {
      final List<String> issues = versionsTableIssues(
        planOf(<List<Step>>[
          <Step>[planStep(1, 1, 'demo', version: '0.2.0')],
        ]),
        _planMd(<String>['| demo | 0.1.0 | 0.9.0 | 01-01 |']),
        demo,
      );
      expect(
        issues,
        contains(
          contains(
            '${_kPrefix}Versions: 01-01 sets demo 0.2.0 but no row says so',
          ),
        ),
      );
      expect(
        issues,
        contains(
          contains(
            '${_kPrefix}Versions: row demo 0.1.0 → 0.9.0 (01-01) matches no '
            "step's version:",
          ),
        ),
      );
    });

    test("reports a From that is not the previous row's To or the baseline "
        '(A15)', () {
      final List<String> issues = versionsTableIssues(
        twoChains,
        _planMd(<String>[
          '| demo | 0.0.5 | 0.2.0 | 01-01 |',
          '| demo | 0.2.1 | 0.3.0 | 02-01 |',
        ]),
        demo,
      );
      expect(
        issues,
        contains(
          contains(
            '${_kPrefix}Versions: row demo (01-01) starts from 0.0.5, '
            'expected 0.1.0',
          ),
        ),
      );
      expect(
        issues,
        contains(
          contains(
            '${_kPrefix}Versions: row demo (02-01) starts from 0.2.1, '
            'expected 0.2.0',
          ),
        ),
      );
    });

    test('reports a missing table when a step sets version: (A15)', () {
      final List<String> issues = versionsTableIssues(
        planOf(<List<Step>>[
          <Step>[planStep(1, 1, 'demo', version: '0.2.0')],
        ]),
        _kNoTable,
        demo,
      );
      expect(
        issues,
        contains(
          contains(
            '${_kPrefix}Versions: no table under ## Versions, but steps set '
            'version:',
          ),
        ),
      );
      expect(
        versionsTableIssues(
          planOf(<List<Step>>[
            <Step>[planStep(1, 1, 'demo')],
          ]),
          _kNoTable,
          demo,
        ),
        isEmpty,
      );
    });

    test(
      'versionRows skips prose and rows with fewer than five cells (A15)',
      () {
        expect(
          versionRows(_planMd(<String>['| demo | 0.1.0 |', 'some prose here'])),
          <VersionRow>[],
        );
      },
    );

    test('lists the missing-row issue before the orphan-row issue (A15)', () {
      expect(
        versionsTableIssues(
          twoChains,
          _planMd(<String>[
            '| demo | 0.1.0 | 0.2.0 | 01-01 |',
            '| demo | 0.2.0 | 0.3.0 | 03-01 |',
          ]),
          demo,
        ),
        <String>[
          '${_kPrefix}Versions: 02-01 sets demo 0.3.0 but no row says so',
          _kOrphanRow,
        ],
      );
    });

    test('checks each package in step order, whatever order its rows are '
        'listed in (A15)', () {
      expect(
        versionsTableIssues(
          twoChains,
          _planMd(<String>[
            '| `demo` | `0.2.0` | `0.3.0` | `02-01` |',
            '| demo | 0.1.0 | 0.2.0 | 01-01 |',
          ]),
          demo,
        ),
        isEmpty,
      );
    });

    test('takes a package with an empty baseline version as having none '
        '(A15)', () {
      expect(
        versionsTableIssues(
          planOf(<List<Step>>[
            <Step>[planStep(1, 1, 'demo', version: '0.2.0')],
          ]),
          _planMd(<String>['| demo | 0.0.5 | 0.2.0 | 01-01 |']),
          <String, PackageBaseline>{'demo': baselineAt('')},
        ),
        isEmpty,
      );
    });

    test('chains From from each row when a package has no baseline (A15)', () {
      expect(
        versionsTableIssues(
          twoChains,
          _planMd(<String>[
            '| demo | 0.0.5 | 0.2.0 | 01-01 |',
            '| demo | 0.2.1 | 0.3.0 | 02-01 |',
          ]),
          <String, PackageBaseline>{},
        ),
        <String>[
          '${_kPrefix}Versions: row demo (02-01) starts from 0.2.1, expected 0.2.0',
        ],
      );
    });
  });
}
