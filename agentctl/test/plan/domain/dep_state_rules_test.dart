import 'package:agentctl/src/plan/domain/dep_state_rules.dart';
import 'package:agentctl/src/plan/domain/entities/package_baseline.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';

Step _step(
  int chain,
  int n,
  String pkg, {
  List<String> add = const <String>[],
  List<String> remove = const <String>[],
  List<String> upgrade = const <String>[],
  String tdd = 'strict',
}) => planStep(
  chain,
  n,
  pkg,
  add: add,
  remove: remove,
  upgrade: upgrade,
  tdd: tdd,
);

Plan _plan(List<Step> steps) => planOf(<List<Step>>[steps]);

void main() {
  final Map<String, PackageBaseline> baselines = <String, PackageBaseline>{
    'demo': const PackageBaseline(
      version: '0.1.0',
      deps: <String>{'collection', 'fpdart', 'local'},
      devDeps: <String>{},
      flutter: true,
      constraints: <String, String>{
        'collection': '^1.19.0',
        'fpdart': '^1.2.0',
      },
    ),
    'tool/agentctl': const PackageBaseline(
      version: '0.1.0',
      deps: <String>{},
      devDeps: <String>{},
      flutter: false,
    ),
  };

  group('dependency state rules', () {
    test('rejects adding a package the baseline already depends on, '
        'pointing at upgrade: (A3)', () {
      final List<String> issues = depStateIssues(
        _plan(<Step>[
          _step(1, 1, 'demo', add: <String>['fpdart:^1.3.0']),
        ]),
        baselines,
      );
      expect(issues, <String>[
        'docs/specs/topic/chains/01-a/01-01-a.md: deps: demo already depends on fpdart; change its constraint with upgrade:',
      ]);
    });

    test('rejects adding a package an earlier step added, pointing at '
        'upgrade: (A3)', () {
      final List<String> issues = depStateIssues(
        _plan(<Step>[
          _step(1, 1, 'demo', add: <String>['equatable:^2.0.0']),
          _step(1, 2, 'demo', add: <String>['equatable:^2.0.0']),
        ]),
        baselines,
      );
      expect(issues, <String>[
        'docs/specs/topic/chains/01-a/01-02-a.md: deps: demo already depends on equatable; change its constraint with upgrade:',
      ]);
    });

    test('accepts an upgrade to a new constraint and rejects one equal '
        'to the current constraint (A3)', () {
      final List<String> accepted = depStateIssues(
        _plan(<Step>[
          _step(1, 1, 'demo', upgrade: <String>['fpdart:^1.3.0']),
        ]),
        baselines,
      );
      expect(accepted, isEmpty);

      final List<String> rejected = depStateIssues(
        _plan(<Step>[
          _step(1, 1, 'demo', upgrade: <String>['fpdart:>=1.2.0 <2.0.0']),
        ]),
        baselines,
      );
      expect(rejected, <String>[
        'docs/specs/topic/chains/01-a/01-01-a.md: deps: upgrade: fpdart is already ^1.2.0 in demo',
      ]);
    });

    test('rejects an upgrade of a package not depended on, including one '
        'an earlier step removed (A3)', () {
      final List<String> unknown = depStateIssues(
        _plan(<Step>[
          _step(1, 1, 'demo', upgrade: <String>['dartz:^0.10.0']),
        ]),
        baselines,
      );
      expect(unknown, <String>[
        'docs/specs/topic/chains/01-a/01-01-a.md: deps: demo does not depend on dartz',
      ]);

      final List<String> removed = depStateIssues(
        _plan(<Step>[
          _step(1, 1, 'demo', remove: <String>['fpdart']),
          _step(1, 2, 'demo', upgrade: <String>['fpdart:^1.3.0']),
        ]),
        baselines,
      );
      expect(removed, <String>[
        'docs/specs/topic/chains/01-a/01-02-a.md: deps: demo does not depend on fpdart',
      ]);
    });

    test('rejects an upgrade of a dependency with no pub.dev constraint '
        '(A3)', () {
      final List<String> issues = depStateIssues(
        _plan(<Step>[
          _step(1, 1, 'demo', upgrade: <String>['local:^1.0.0']),
        ]),
        baselines,
      );
      expect(issues, <String>[
        'docs/specs/topic/chains/01-a/01-01-a.md: deps: upgrade: demo does not depend on local from pub.dev',
      ]);
    });

    test("an earlier step's upgrade or add sets the constraint a later "
        'upgrade is compared with (A3)', () {
      final List<String> upgraded = depStateIssues(
        _plan(<Step>[
          _step(1, 1, 'demo', upgrade: <String>['fpdart:^1.3.0']),
          _step(1, 2, 'demo', upgrade: <String>['fpdart:^1.3.0']),
        ]),
        baselines,
      );
      expect(upgraded, <String>[
        'docs/specs/topic/chains/01-a/01-02-a.md: deps: upgrade: fpdart is already ^1.3.0 in demo',
      ]);

      final List<String> added = depStateIssues(
        _plan(<Step>[
          _step(1, 1, 'demo', add: <String>['equatable:^2.0.0']),
          _step(1, 2, 'demo', upgrade: <String>['equatable:^2.0.5']),
        ]),
        baselines,
      );
      expect(added, isEmpty);
    });

    test('rejects removing a package that is no dependency and accepts removing an earlier-added one (A11)', () {
      final List<String> rejected = depStateIssues(
        _plan(<Step>[
          _step(1, 1, 'demo', remove: <String>['equatable']),
        ]),
        baselines,
      );
      expect(rejected, hasLength(1));
      expect(
        rejected.single,
        contains(
          'docs/specs/topic/chains/01-a/01-01-a.md: deps: demo does not '
          'depend on equatable',
        ),
      );

      final List<String> accepted = depStateIssues(
        _plan(<Step>[
          _step(1, 1, 'demo', add: <String>['equatable:^2.0.0']),
          _step(1, 2, 'demo', remove: <String>['equatable']),
        ]),
        baselines,
      );
      expect(accepted, isEmpty);
    });

    test('skips malformed remove entries instead of reporting them', () {
      final List<String> issues = depStateIssues(
        _plan(<Step>[
          _step(1, 1, 'demo', remove: <String>['"{x}"', '"foo:bar"']),
        ]),
        baselines,
      );
      expect(issues, isEmpty);
    });

    test('rejects a characterize step in a Flutter package without '
        'fuzz_support (A12)', () {
      final List<String> issues = depStateIssues(
        _plan(<Step>[_step(1, 1, 'demo', tdd: 'characterize')]),
        baselines,
      );
      expect(issues, hasLength(1));
      expect(
        issues.single,
        contains(
          'docs/specs/topic/chains/01-a/01-01-a.md: deps: a characterize '
          'step in demo needs add: [dev:fuzz_support]',
        ),
      );
    });

    test('accepts a characterize step that adds dev:fuzz_support or follows '
        'a step that did (A12)', () {
      final List<String> own = depStateIssues(
        _plan(<Step>[
          _step(
            1,
            1,
            'demo',
            tdd: 'characterize',
            add: <String>['dev:fuzz_support'],
          ),
        ]),
        baselines,
      );
      expect(own, isEmpty);

      final List<String> earlier = depStateIssues(
        _plan(<Step>[
          _step(1, 1, 'demo', add: <String>['dev:fuzz_support']),
          _step(1, 2, 'demo', tdd: 'characterize'),
        ]),
        baselines,
      );
      expect(earlier, isEmpty);
    });

    test('exempts a characterize step in a pure Dart package (A12)', () {
      final List<String> issues = depStateIssues(
        _plan(<Step>[_step(1, 1, 'tool/agentctl', tdd: 'characterize')]),
        baselines,
      );
      expect(issues, isEmpty);
    });

    test(
      'counts a dev dependency of the baseline as already depended on (A3)',
      () {
        final List<String> issues = depStateIssues(
          _plan(<Step>[
            _step(1, 1, 'demo', add: <String>['mockito:^5.0.0']),
          ]),
          <String, PackageBaseline>{
            'demo': const PackageBaseline(
              version: '0.1.0',
              deps: <String>{},
              devDeps: <String>{'mockito'},
              flutter: false,
            ),
          },
        );
        expect(issues, <String>[
          'docs/specs/topic/chains/01-a/01-01-a.md: deps: demo already depends on mockito; change its constraint with upgrade:',
        ]);
      },
    );

    test('accepts re-adding a baseline dependency that an earlier step removed (A3)', () {
      final List<String> issues = depStateIssues(
        _plan(<Step>[
          _step(1, 1, 'demo', remove: <String>['collection']),
          _step(1, 2, 'demo', add: <String>['collection:^1.20.0']),
        ]),
        baselines,
      );
      expect(issues, isEmpty);
    });

    test('rejects removing a baseline dependency twice (A11)', () {
      final List<String> issues = depStateIssues(
        _plan(<Step>[
          _step(1, 1, 'demo', remove: <String>['collection']),
          _step(1, 2, 'demo', remove: <String>['collection']),
        ]),
        baselines,
      );
      expect(issues, <String>[
        'docs/specs/topic/chains/01-a/01-02-a.md: deps: demo does not depend on collection',
      ]);
    });

    test(
      'reports a removal from a package missing from the baselines (A11)',
      () {
        final List<String> issues = depStateIssues(
          _plan(<Step>[
            _step(1, 1, 'ghost', remove: <String>['x']),
          ]),
          baselines,
        );
        expect(issues, <String>[
          'docs/specs/topic/chains/01-a/01-01-a.md: deps: ghost does not depend on x',
        ]);
      },
    );

    test(
      'skips a malformed add entry and an upgrade without a constraint (A3)',
      () {
        final List<String> issues = depStateIssues(
          _plan(<Step>[
            _step(
              1,
              1,
              'demo',
              add: <String>['{x}'],
              upgrade: <String>['fpdart'],
            ),
          ]),
          baselines,
        );
        expect(issues, isEmpty);
      },
    );

    test('exempts fuzz_support itself and accepts a baseline fuzz_support dependency (A12)', () {
      final Map<String, PackageBaseline> withFuzz = <String, PackageBaseline>{
        ...baselines,
        'fuzz_support': const PackageBaseline(
          version: '0.1.0',
          deps: <String>{},
          devDeps: <String>{},
          flutter: true,
        ),
        'app': const PackageBaseline(
          version: '0.1.0',
          deps: <String>{'fuzz_support'},
          devDeps: <String>{},
          flutter: true,
        ),
      };
      final List<String> issues = depStateIssues(
        _plan(<Step>[
          _step(1, 1, 'fuzz_support', tdd: 'characterize'),
          _step(1, 2, 'app', tdd: 'characterize'),
        ]),
        withFuzz,
      );
      expect(issues, isEmpty);
    });
  });
}
