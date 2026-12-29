import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/reporting/domain/estimates.dart';
import 'package:agentctl/src/workspace/data/io/io_shell.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';

void main() {
  group('actualsFor', () {
    test('10-01 09:00 to 10-03 21:00 over 23 steps is 2.5 days at 9.2 steps per day (A45)', () {
      final Actuals a = actualsFor(
        start: DateTime.utc(2026, 10, 1, 9),
        end: DateTime.utc(2026, 10, 3, 21),
        plannedSteps: 23,
      );
      expect(a.days, 2.5);
      expect(a.stepsPerDay, 9.2);
    });
  });

  group('driftReport', () {
    const Actuals actual = Actuals(days: 2.5, stepsPerDay: 9.2);

    test('the drift report says 0.5 days ahead of plan and shows scope drift in steps (A45)', () {
      final String report = driftReport(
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
      final String report = driftReport(
        plannedSteps: 23,
        plannedDays: 2,
        actual: actual,
      );
      expect(report, contains('Speed: 0.5 days behind plan'));
    });

    test('the drift report omits the estimate columns when the feature had no milestone estimate', () {
      final String report = driftReport(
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
      await f.git(<String>['add', '.']);
      final ProcResult r = await f.ws.shell.runWithEnv(
        'git',
        <String>['commit', '-q', '-m', '$subject\n\n$trailers'],
        cwd: f.ws.root,
        env: <String, String>{
          'GIT_COMMITTER_DATE': date,
          'GIT_AUTHOR_DATE': date,
        },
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
          await featureStartedAt(repoFor(f.ws), 'topic'),
          DateTime.utc(2026, 10, 1, 9),
        );
      },
    );

    test('is null without a start commit', () async {
      expect(await featureStartedAt(repoFor(f.ws), 'topic'), isNull);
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
      final GateResult r = estimates(f.ws, configured: 10);
      expect(r.ok, isTrue);
      expect(r.data, <String, num>{
        'median': 8.7,
        'finished': 2,
        'recommended': 10,
      });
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
        final GateResult r = estimates(f.ws, configured: 10);
        expect(r.data, <String, num>{
          'median': 8.0,
          'finished': 3,
          'recommended': 8.0,
        });
        expect(r.summary, contains('recommended 8.0'));
      },
    );

    test('estimates ignores specs without steps_per_day_actual', () {
      spec('a', '8.0');
      spec('b');
      final GateResult r = estimates(f.ws, configured: 10);
      expect(r.data['finished'], 1);
      expect(r.data['median'], 8.0);
    });

    test('with no specs folder there are no finished features', () {
      final Workspace bare = Workspace(
        '/w',
        const IoShell(),
        files: MemoryFileStore(),
      );
      final GateResult r = estimates(bare, configured: 10);
      expect(r.ok, isTrue);
      expect(r.data, <String, Object?>{
        'median': null,
        'finished': 0,
        'recommended': 10,
      });
      expect(r.summary, 'no finished features yet — keep 10');
    });

    test('a single finished feature is counted in the singular', () {
      spec('a', '8.0');
      final GateResult r = estimates(f.ws, configured: 10);
      expect(
        r.summary,
        '1 finished feature, median 8 steps/day — keep 10 until 3 are finished',
      );
    });

    test('once three are finished the summary gives the recommendation and '
        'the configured value', () {
      spec('a', '8.0');
      spec('b', '9.4');
      spec('c', '7.0');
      final GateResult r = estimates(f.ws, configured: 10);
      expect(
        r.summary,
        '3 finished features, median 8 steps/day — recommended 8.0 (configured 10)',
      );
    });

    test(
      'an even count takes the mean of the middle two and recommends it',
      () {
        spec('a', '7.0');
        spec('b', '8.0');
        spec('c', '9.0');
        spec('d', '10.0');
        final GateResult r = estimates(f.ws, configured: 10);
        expect(r.data, <String, Object?>{
          'median': 8.5,
          'finished': 4,
          'recommended': 8.5,
        });
        expect(
          r.summary,
          '4 finished features, median 8.5 steps/day — recommended 8.5 (configured 10)',
        );
      },
    );

    test('estimates skips loose files and folders without requirements.md', () {
      spec('a', '8.0');
      f
        ..write('docs/specs/loose.md', 'x\n')
        ..write('docs/specs/notes/todo.md', 'x\n');
      final GateResult r = estimates(f.ws, configured: 10);
      expect(r.data['finished'], 1);
      expect(r.data['median'], 8.0);
    });

    test(
      'estimates leaves out a steps_per_day_actual that is not a number',
      () {
        spec('a', '8.0');
        spec('b', 'fast');
        final GateResult r = estimates(f.ws, configured: 10);
        expect(r.data['finished'], 1);
        expect(r.data['median'], 8.0);
      },
    );
  });
}
