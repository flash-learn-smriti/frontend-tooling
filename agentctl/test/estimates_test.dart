import 'package:agentctl/src/estimates.dart';
import 'package:agentctl/src/orchestrator/repo.dart';
import 'package:test/test.dart';

import '_fixture.dart';

void main() {
  group('actualsFor', () {
    test('10-01 09:00 to 10-03 21:00 over 23 steps is 2.5 days at 9.2 steps per day (A45)', () {
      final a = actualsFor(
        start: DateTime.utc(2026, 10, 1, 9),
        end: DateTime.utc(2026, 10, 3, 21),
        plannedSteps: 23,
      );
      expect(a.days, 2.5);
      expect(a.stepsPerDay, 9.2);
    });
  });

  group('driftReport', () {
    const actual = Actuals(days: 2.5, stepsPerDay: 9.2);

    test('the drift report says 0.5 days ahead of plan and shows scope drift in steps (A45)', () {
      final report = driftReport(
        estimateSteps: 20,
        estimateDays: 3,
        plannedSteps: 23,
        plannedDays: 3,
        actual: actual,
      );
      expect(report, contains('| Estimate (milestone) | 20 | 3 |'));
      expect(report, contains('| Plan | 23 | 3 |'));
      expect(report, contains('| Actual | 23 | 2.5 |'));
      expect(report, contains('Speed: 0.5 days ahead of plan'));
      expect(report, contains('Scope: +3 steps vs. the milestone estimate'));
    });

    test('a slower feature is behind plan', () {
      final report = driftReport(
        plannedSteps: 23,
        plannedDays: 2,
        actual: actual,
      );
      expect(report, contains('Speed: 0.5 days behind plan'));
    });

    test('the drift report omits the estimate columns when the feature had no milestone estimate', () {
      final report = driftReport(
        plannedSteps: 23,
        plannedDays: 3,
        actual: actual,
      );
      expect(report, isNot(contains('Estimate')));
      expect(report, isNot(contains('Scope')));
      expect(report, contains('| Plan | 23 | 3 |'));
    });
  });

  group('featureStartedAt', () {
    late Fixture f;
    setUp(() async => f = await Fixture.create());
    tearDown(() => f.dispose());

    Future<void> commit(String subject, String date, String trailers) async {
      f.write('f.txt', '$subject\n');
      await f.git(['add', '.']);
      final r = await f.ws.shell.runWithEnv(
        'git',
        ['commit', '-q', '-m', '$subject\n\n$trailers'],
        cwd: f.ws.root,
        env: {'GIT_COMMITTER_DATE': date, 'GIT_AUTHOR_DATE': date},
      );
      expect(r.ok, isTrue, reason: r.output);
    }

    test(
      'the start is the earliest Agent-Phase start commit of the topic',
      () async {
        await commit(
          'other topic',
          '2026-09-01T09:00:00Z',
          'Agent-Topic: other\nAgent-Phase: start',
        );
        await commit(
          'chain 02',
          '2026-10-03T09:00:00Z',
          'Agent-Topic: topic\nAgent-Chain: 02\nAgent-Phase: start',
        );
        await commit(
          'chain 01 start',
          '2026-10-01T09:00:00Z',
          'Agent-Topic: topic\nAgent-Chain: 01\nAgent-Phase: start',
        );
        await commit(
          'a step',
          '2026-09-15T09:00:00Z',
          'Agent-Topic: topic\nAgent-Chain: 01\nAgent-Phase: red',
        );
        expect(
          await featureStartedAt(Repo(f.ws), 'topic'),
          DateTime.utc(2026, 10, 1, 9),
        );
      },
    );

    test('is null without a start commit', () async {
      expect(await featureStartedAt(Repo(f.ws), 'topic'), isNull);
    });
  });

  group('estimates', () {
    late Fixture f;
    setUp(() async => f = await Fixture.create());
    tearDown(() => f.dispose());

    void spec(String topic, [String? perDay]) => f.write(
      'docs/specs/$topic/requirements.md',
      '---\ntopic: $topic\n${perDay == null ? '' : 'steps_per_day_actual: $perDay\n'}---\n# $topic\n',
    );

    test('estimates reports the median of two finished features and keeps the configured 10 (A46)', () {
      spec('a', '8.0');
      spec('b', '9.4');
      final r = estimates(f.ws, configured: 10);
      expect(r.ok, isTrue);
      expect(r.data, {'median': 8.7, 'finished': 2, 'recommended': 10});
      expect(
        r.summary,
        '2 finished features, median 8.7 steps/day — keep 10 until 3 are finished',
      );
    });

    test(
      'estimates recommends the median once three features are finished (A46)',
      () {
        spec('a', '8.0');
        spec('b', '9.4');
        spec('c', '7.0');
        final r = estimates(f.ws, configured: 10);
        expect(r.data, {'median': 8.0, 'finished': 3, 'recommended': 8.0});
        expect(r.summary, contains('recommended 8.0'));
      },
    );

    test('estimates ignores specs without steps_per_day_actual', () {
      spec('a', '8.0');
      spec('b');
      final r = estimates(f.ws, configured: 10);
      expect(r.data['finished'], 1);
      expect(r.data['median'], 8.0);
    });
  });
}
