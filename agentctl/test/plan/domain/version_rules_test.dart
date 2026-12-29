import 'package:agentctl/src/plan/domain/entities/package_baseline.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/plan/domain/version_rules.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';

void main() {
  final Map<String, PackageBaseline> demo = <String, PackageBaseline>{
    'demo': baselineAt('0.1.0'),
  };
  final Map<String, PackageBaseline> app = <String, PackageBaseline>{
    'smriti': baselineAt('0.5.9+0'),
  };

  group('step version rules', () {
    test("requires version: on a chain's first step that names a package "
        '(A13)', () {
      final List<String> issues = stepVersionIssues(
        planOf(<List<Step>>[
          <Step>[planStep(1, 1, 'demo')],
        ]),
        demo,
      );
      expect(issues, hasLength(1));
      expect(
        issues.single,
        contains(
          "docs/specs/topic/chains/01-a/01-01-a.md: version: chain 01's first "
          'step on demo must set its version',
        ),
      );
    });

    test('rejects version: on a later step of the same chain (A13)', () {
      final List<String> issues = stepVersionIssues(
        planOf(<List<Step>>[
          <Step>[
            planStep(1, 1, 'demo', version: '0.2.0'),
            planStep(1, 2, 'demo', version: '0.3.0'),
          ],
        ]),
        demo,
      );
      expect(issues, hasLength(1));
      expect(
        issues.single,
        contains(
          "docs/specs/topic/chains/01-a/01-02-a.md: version: demo's version "
          'is set by 01-01 in chain 01; drop it here',
        ),
      );
    });

    test('rejects a malformed version, including one that drops the '
        "baseline's build number (A13, A14)", () {
      final List<String> plain = stepVersionIssues(
        planOf(<List<Step>>[
          <Step>[planStep(1, 1, 'demo', version: '0.2')],
        ]),
        demo,
      );
      expect(plain, hasLength(1));
      expect(
        plain.single,
        contains('version: "0.2" for demo is not major.minor.patch'),
      );

      final List<String> built = stepVersionIssues(
        planOf(<List<Step>>[
          <Step>[planStep(1, 1, 'smriti', version: '0.5.10')],
        ]),
        app,
      );
      expect(built, hasLength(1));
      expect(
        built.single,
        contains('version: "0.5.10" for smriti is not major.minor.patch+build'),
      );
    });

    test('measures chain 01 from the baseline and chain 02 from chain 01 '
        '(A13)', () {
      final List<String> issues = stepVersionIssues(
        planOf(<List<Step>>[
          <Step>[planStep(1, 1, 'demo', version: '0.2.0')],
          <Step>[
            planStep(2, 1, 'demo', version: '0.2.0'),
            planStep(2, 2, 'demo'),
          ],
        ]),
        demo,
      );
      expect(issues, hasLength(1));
      expect(
        issues.single,
        contains(
          'docs/specs/topic/chains/02-a/02-01-a.md: version: demo 0.2.0 is '
          'not one step from 0.2.0 (next patch, minor or major)',
        ),
      );

      final List<String> skip = stepVersionIssues(
        planOf(<List<Step>>[
          <Step>[planStep(1, 1, 'demo', version: '0.2.0')],
          <Step>[planStep(2, 1, 'demo', version: '0.4.0')],
        ]),
        demo,
      );
      expect(skip, hasLength(1));
      expect(
        skip.single,
        contains(
          'version: demo 0.4.0 is not one step from 0.2.0 '
          '(next patch, minor or major)',
        ),
      );
    });

    test("requires the app's build number to grow by one (A14)", () {
      final List<String> issues = stepVersionIssues(
        planOf(<List<Step>>[
          <Step>[planStep(1, 1, 'smriti', version: '0.5.10+0')],
        ]),
        app,
      );
      expect(issues, hasLength(1));
      expect(
        issues.single,
        contains(
          'version: smriti 0.5.10+0 must raise the build number of 0.5.9+0 '
          'by one',
        ),
      );
    });

    test('accepts a plan whose versions rise one step per chain (A13)', () {
      final List<String> issues = stepVersionIssues(
        planOf(<List<Step>>[
          <Step>[
            planStep(1, 1, 'demo', version: '0.2.0'),
            planStep(1, 2, 'smriti', version: '0.5.10+1'),
          ],
          <Step>[planStep(2, 1, 'demo', version: '0.3.0')],
          <Step>[planStep(3, 1, 'demo', version: '1.0.0')],
        ]),
        <String, PackageBaseline>{...demo, ...app},
      );
      expect(issues, isEmpty);
    });

    test('reports a version that skips a minor when its minor is non-zero '
        '(A13)', () {
      final List<String> issues = stepVersionIssues(
        planOf(<List<Step>>[
          <Step>[planStep(1, 1, 'demo', version: '1.1.0')],
        ]),
        demo,
      );
      const String message =
          'docs/specs/topic/chains/01-a/01-01-a.md: version: demo 1.1.0 is not '
          'one step from 0.1.0 (next patch, minor or major)';
      expect(issues, <String>[message]);
    });

    test('checks the core step before the build number (A14)', () {
      final List<String> issues = stepVersionIssues(
        planOf(<List<Step>>[
          <Step>[planStep(1, 1, 'smriti', version: '0.5.11+1')],
        ]),
        app,
      );
      const String message =
          'docs/specs/topic/chains/01-a/01-01-a.md: version: smriti 0.5.11+1 is '
          'not one step from 0.5.9+0 (next patch, minor or major)';
      expect(issues, <String>[message]);
    });

    test('accepts a first version on a package with no baseline (A13)', () {
      expect(
        stepVersionIssues(
          planOf(<List<Step>>[
            <Step>[planStep(1, 1, 'demo', version: '0.2.0')],
          ]),
          <String, PackageBaseline>{},
        ),
        isEmpty,
      );
    });

    test('rejects a malformed first version on a package with no baseline '
        '(A13)', () {
      expect(
        stepVersionIssues(
          planOf(<List<Step>>[
            <Step>[planStep(1, 1, 'demo', version: '0.2')],
          ]),
          <String, PackageBaseline>{},
        ),
        <String>[
          'docs/specs/topic/chains/01-a/01-01-a.md: version: "0.2" for demo is not major.minor.patch',
        ],
      );
    });

    test('treats an empty baseline version as no baseline (A13)', () {
      expect(
        stepVersionIssues(
          planOf(<List<Step>>[
            <Step>[planStep(1, 1, 'demo', version: '0.2.0')],
          ]),
          <String, PackageBaseline>{'demo': baselineAt('')},
        ),
        isEmpty,
      );
    });
  });
}
