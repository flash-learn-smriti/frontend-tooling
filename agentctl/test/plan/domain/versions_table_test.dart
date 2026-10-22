import 'package:agentctl/src/plan/domain/versions_table.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';

String _planMd(List<String> rows) =>
    '# Plan\n\n## Decisions\n\n| # | Topic |\n| --- | --- |\n| D1 | x |\n\n'
    '## Versions\n\n| Package | From | To | Step |\n| --- | --- | --- | --- |\n'
    '${rows.join('\n')}\n';

const _noTable = '# Plan\n\n## Decisions\n\nnone\n';
const _prefix = 'docs/specs/topic/plan.md: ';

void main() {
  final demo = {'demo': baselineAt('0.1.0')};
  final twoChains = planOf([
    [planStep(1, 1, 'demo', version: '0.2.0')],
    [planStep(2, 1, 'demo', version: '0.3.0')],
  ]);

  group('versions table', () {
    test('versionRows reads package, from, to and step without backticks '
        '(A15)', () {
      final rows = versionRows(
        _planMd([
          '| demo | 0.1.0 | 0.2.0 | 01-01 |',
          '| `demo` | `0.2.0` | `0.3.0` | `02-01` |',
        ]),
      );
      expect(rows, [
        (package: 'demo', from: '0.1.0', to: '0.2.0', step: '01-01'),
        (package: 'demo', from: '0.2.0', to: '0.3.0', step: '02-01'),
      ]);
      expect(versionRows(_noTable), isNull);
    });

    test("accepts a table that matches every step's version: (A15)", () {
      final issues = versionsTableIssues(
        twoChains,
        _planMd([
          '| demo | 0.1.0 | 0.2.0 | 01-01 |',
          '| `demo` | `0.2.0` | `0.3.0` | `02-01` |',
        ]),
        demo,
      );
      expect(issues, isEmpty);
    });

    test('reports a step version without a row and a row without a step '
        '(A15)', () {
      final issues = versionsTableIssues(
        twoChains,
        _planMd([
          '| demo | 0.1.0 | 0.2.0 | 01-01 |',
          '| demo | 0.2.0 | 0.3.0 | 03-01 |',
        ]),
        demo,
      );
      expect(
        issues,
        contains(
          contains(
            '${_prefix}Versions: 02-01 sets demo 0.3.0 but no row says so',
          ),
        ),
      );
      expect(
        issues,
        contains(
          contains(
            '${_prefix}Versions: row demo 0.2.0 → 0.3.0 (03-01) matches no '
            "step's version:",
          ),
        ),
      );
    });

    test("reports a row whose To differs from its step's version: (A15)", () {
      final issues = versionsTableIssues(
        planOf([
          [planStep(1, 1, 'demo', version: '0.2.0')],
        ]),
        _planMd(['| demo | 0.1.0 | 0.9.0 | 01-01 |']),
        demo,
      );
      expect(
        issues,
        contains(
          contains(
            '${_prefix}Versions: 01-01 sets demo 0.2.0 but no row says so',
          ),
        ),
      );
      expect(
        issues,
        contains(
          contains(
            '${_prefix}Versions: row demo 0.1.0 → 0.9.0 (01-01) matches no '
            "step's version:",
          ),
        ),
      );
    });

    test("reports a From that is not the previous row's To or the baseline "
        '(A15)', () {
      final issues = versionsTableIssues(
        twoChains,
        _planMd([
          '| demo | 0.0.5 | 0.2.0 | 01-01 |',
          '| demo | 0.2.1 | 0.3.0 | 02-01 |',
        ]),
        demo,
      );
      expect(
        issues,
        contains(
          contains(
            '${_prefix}Versions: row demo (01-01) starts from 0.0.5, '
            'expected 0.1.0',
          ),
        ),
      );
      expect(
        issues,
        contains(
          contains(
            '${_prefix}Versions: row demo (02-01) starts from 0.2.1, '
            'expected 0.2.0',
          ),
        ),
      );
    });

    test('reports a missing table when a step sets version: (A15)', () {
      final issues = versionsTableIssues(
        planOf([
          [planStep(1, 1, 'demo', version: '0.2.0')],
        ]),
        _noTable,
        demo,
      );
      expect(
        issues,
        contains(
          contains(
            '${_prefix}Versions: no table under ## Versions, but steps set '
            'version:',
          ),
        ),
      );
      expect(
        versionsTableIssues(
          planOf([
            [planStep(1, 1, 'demo')],
          ]),
          _noTable,
          demo,
        ),
        isEmpty,
      );
    });
  });
}
