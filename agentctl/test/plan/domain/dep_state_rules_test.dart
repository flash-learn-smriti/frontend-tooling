import 'package:agentctl/src/plan/domain/dep_state_rules.dart';
import 'package:agentctl/src/plan/domain/entities/package_baseline.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';

Step _step(
  int chain,
  int n,
  String pkg, {
  List<String> add = const [],
  List<String> remove = const [],
  String tdd = 'strict',
}) => planStep(chain, n, pkg, add: add, remove: remove, tdd: tdd);

Plan _plan(List<Step> steps) => planOf([steps]);

void main() {
  final baselines = {
    'demo': PackageBaseline(
      version: '0.1.0',
      deps: {'collection'},
      devDeps: {},
      flutter: true,
    ),
    'tool/agentctl': PackageBaseline(
      version: '0.1.0',
      deps: {},
      devDeps: {},
      flutter: false,
    ),
  };

  group('dependency state rules', () {
    test('rejects adding a package the baseline already depends on (A11)', () {
      final issues = depStateIssues(
        _plan([
          _step(1, 1, 'demo', add: ['collection:^1.19.0']),
        ]),
        baselines,
      );
      expect(issues, hasLength(1));
      expect(
        issues.single,
        contains(
          'docs/specs/topic/chains/01-a/01-01-a.md: deps: demo already '
          'depends on collection; changing a constraint is out of scope',
        ),
      );
    });

    test('rejects adding a package an earlier step added (A11)', () {
      final issues = depStateIssues(
        _plan([
          _step(1, 1, 'demo', add: ['equatable:^2.0.0']),
          _step(1, 2, 'demo', add: ['equatable:^2.0.0']),
        ]),
        baselines,
      );
      expect(issues, hasLength(1));
      expect(
        issues.single,
        contains(
          'docs/specs/topic/chains/01-a/01-02-a.md: deps: demo already '
          'depends on equatable; changing a constraint is out of scope',
        ),
      );
    });

    test('rejects removing a package that is no dependency and accepts '
        'removing one an earlier step added (A11)', () {
      final rejected = depStateIssues(
        _plan([
          _step(1, 1, 'demo', remove: ['equatable']),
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

      final accepted = depStateIssues(
        _plan([
          _step(1, 1, 'demo', add: ['equatable:^2.0.0']),
          _step(1, 2, 'demo', remove: ['equatable']),
        ]),
        baselines,
      );
      expect(accepted, isEmpty);
    });

    test('skips malformed remove entries instead of reporting them', () {
      final issues = depStateIssues(
        _plan([
          _step(1, 1, 'demo', remove: ['"{x}"', '"foo:bar"']),
        ]),
        baselines,
      );
      expect(issues, isEmpty);
    });

    test('rejects a characterize step in a Flutter package without '
        'fuzz_support (A12)', () {
      final issues = depStateIssues(
        _plan([_step(1, 1, 'demo', tdd: 'characterize')]),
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
      final own = depStateIssues(
        _plan([
          _step(1, 1, 'demo', tdd: 'characterize', add: ['dev:fuzz_support']),
        ]),
        baselines,
      );
      expect(own, isEmpty);

      final earlier = depStateIssues(
        _plan([
          _step(1, 1, 'demo', add: ['dev:fuzz_support']),
          _step(1, 2, 'demo', tdd: 'characterize'),
        ]),
        baselines,
      );
      expect(earlier, isEmpty);
    });

    test('exempts a characterize step in a pure Dart package (A12)', () {
      final issues = depStateIssues(
        _plan([_step(1, 1, 'tool/agentctl', tdd: 'characterize')]),
        baselines,
      );
      expect(issues, isEmpty);
    });
  });
}
