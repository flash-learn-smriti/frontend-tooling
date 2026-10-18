import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/config.dart' show Budgets;
import 'package:agentctl/src/orchestrator/claude.dart';
import 'package:agentctl/src/orchestrator/ledger.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/chain_run_harness.dart';
import '../../../support/fake_github.dart';
import '../../../support/fake_runner.dart';

void main() {
  late Fixture f;
  late Directory origin;
  late StatePaths paths;

  setUp(() async {
    (f, origin) = await chainFixture();
    paths = StatePaths(
      Directory.systemTemp.createTempSync('agentctl_state_').path,
    );
  });
  tearDown(() {
    f.dispose();
    origin.deleteSync(recursive: true);
    Directory(paths.dir).deleteSync(recursive: true);
  });

  group('one skeptic per reviewer run', () {
    /// Reviewers return as many findings as [found] gives for their key
    /// (`review/spec/01-01`, `review/quality/B1`); skeptics answer [skeptic],
    /// by default refuting everything.
    FakeRunner runnerOf(
      Map<String, int> found, {
      AgentOutcome Function(AgentSpec spec)? skeptic,
      void Function(AgentSpec spec)? afterWork,
    }) => FakeRunner((spec) {
      if (spec.role == 'spec-reviewer' || spec.role == 'quality-reviewer') {
        final n = found[spec.env['AGENT_KEY']] ?? 0;
        return result(spec, {
          'findings': [for (var i = 0; i < n; i++) finding('finding $i')],
        });
      }
      if (spec.role == 'skeptic') {
        return (skeptic ?? (s) => verdicts(s, refuteAll: true))(spec);
      }
      final done = defaultAgent(f, spec);
      afterWork?.call(spec);
      return done;
    });

    Future<int> run(
      FakeRunner runner, {
      Budgets budgets = const Budgets(),
      bool retry = false,
    }) => chainRun(
      f,
      paths,
      runner: runner,
      gates: FakeGates(),
      gh: FakeGitHub(),
      budgets: budgets,
      retry: retry,
    ).run();

    List<AgentSpec> skeptics(FakeRunner r) => [
      for (final s in r.calls)
        if (s.role == 'skeptic') s,
    ];

    List<Map<String, Object?>> verdictRecords() =>
        Ledger(paths.ledger('01'))
            .read()
            .where((r) => r['kind'] == 'verdict')
            .toList();

    test('a spec review of two steps, 3 findings and 0, launches one skeptic '
        "that gets all three ids and that step's diff", () async {
      final r = runnerOf({'review/spec/01-01': 3});
      expect(await run(r), 0);
      final launched = skeptics(r);
      expect(launched, hasLength(1));
      expect(launched.single.env['AGENT_KEY'], 'review/spec/01-01-skeptic');
      final brief = launched.single.prompt;
      expect(findingIds(launched.single), ['S1', 'S2', 'S3']);
      expect(brief, contains('+// 01-01/green'));
      expect(brief, isNot(contains('01-02/green')));
    });

    test('records one verdict per finding in the ledger', () async {
      final r = runnerOf({
        'review/spec/01-01': 3,
      }, skeptic: (s) => verdicts(s, refute: {'S2'}));
      expect(await run(r), 0);
      expect(
        [
          for (final v in verdictRecords())
            '${v['stage']} ${v['id']} ${v['refuted']} ${v['source']}',
        ],
        ['spec S1 false 01-01', 'spec S2 true 01-01', 'spec S3 false 01-01'],
      );
    });

    test('findings of two reviewer runs are never mixed: 2 launches for 6 '
        'findings', () async {
      final r = runnerOf({'review/spec/01-01': 3, 'review/spec/01-02': 3});
      expect(await run(r), 0);
      final launched = skeptics(r);
      expect(
        [for (final s in launched) findingIds(s)],
        [
          ['S1', 'S2', 'S3'],
          ['S4', 'S5', 'S6'],
        ],
      );
      expect(launched.last.prompt, contains('+// 01-02/green'));
    });

    test(
      'a quality review of two batches launches a skeptic per batch',
      () async {
        // Two files of about 30k characters do not fit one 40k batch.
        final padding = '${List.filled(500, '// ${'x' * 56}').join('\n')}\n';
        final r = runnerOf(
          {'review/quality/B1': 2, 'review/quality/B2': 2},
          afterWork: (spec) {
            if (spec.env['AGENT_STEP'] != '01-01') return;
            if (spec.role == 'test-writer' || spec.role == 'implementer') {
              final file = spec.role == 'test-writer'
                  ? 'packages/demo/test/answer_01_01_test.dart'
                  : 'packages/demo/lib/demo.dart';
              f.write(file, '${f.ws.read(file)}$padding');
            }
          },
        );
        expect(await run(r), 0);
        expect([
          for (final s in r.calls)
            if (s.role == 'quality-reviewer') s,
        ], hasLength(2));
        final launched = skeptics(r);
        expect(
          [for (final s in launched) s.env['AGENT_KEY']],
          ['review/quality/B1-skeptic', 'review/quality/B2-skeptic'],
        );
        expect(findingIds(launched[0]), ['Q1', 'Q2']);
        expect(findingIds(launched[1]), ['Q3', 'Q4']);
        expect(launched[0].prompt, contains('packages/demo/lib/demo.dart'));
        expect(launched[0].prompt, isNot(contains('answer_01_01_test.dart')));
        expect(launched[1].prompt, contains('answer_01_01_test.dart'));
      },
    );

    test('a finding without a verdict gets one more skeptic', () async {
      var first = true;
      final r = runnerOf(
        {'review/spec/01-01': 3},
        skeptic: (s) {
          final omit = first ? {'S3'} : <String>{};
          first = false;
          return verdicts(s, refuteAll: true, omit: omit);
        },
      );
      expect(await run(r), 0);
      final launched = skeptics(r);
      expect(launched, hasLength(2));
      expect(findingIds(launched[1]), ['S3']);
      expect(
        [for (final v in verdictRecords()) '${v['id']} ${v['refuted']}'],
        ['S1 true', 'S2 true', 'S3 true'],
      );
    });

    test(
      'a finding still without a verdict is confirmed, not dropped',
      () async {
        final r = runnerOf({
          'review/spec/01-01': 3,
        }, skeptic: (s) => verdicts(s, refuteAll: true, omit: {'S3'}));
        expect(await run(r), 0);
        expect(skeptics(r), hasLength(2));
        final commits = await chainCommits(f);
        expect([
          for (final c in commits)
            if (c.review == 'spec') '${c.phase} ${c.finding ?? ''}'.trim(),
        ], contains('review-fix S3'));
        expect(
          [for (final v in verdictRecords()) '${v['id']} ${v['refuted']}'],
          ['S1 true', 'S2 true', 'S3 false'],
        );
      },
    );

    test('a verdict for an id outside the group is ignored', () async {
      final r = runnerOf(
        {'review/spec/01-01': 1},
        skeptic: (s) => result(s, {
          'verdicts': [
            {'id': 'S9', 'refuted': true, 'reasoning': 'r'},
            {'id': 'S1', 'refuted': true, 'reasoning': 'r'},
          ],
        }),
      );
      expect(await run(r), 0);
      expect(skeptics(r), hasLength(1));
      expect(verdictRecords().map((v) => v['id']), ['S1']);
    });

    test('a group over skeptic_batch is split in order', () async {
      final r = runnerOf({'review/spec/01-01': 10});
      expect(await run(r, budgets: const Budgets(skepticBatch: 8)), 0);
      final launched = skeptics(r);
      expect(launched, hasLength(2));
      expect(findingIds(launched[0]), [for (var i = 1; i <= 8; i++) 'S$i']);
      expect(findingIds(launched[1]), ['S9', 'S10']);
      expect(launched[0].env['AGENT_KEY'], isNot(launched[1].env['AGENT_KEY']));
    });

    test(
      'a halt between groups resumes at the next unchallenged group',
      () async {
        var launches = 0;
        final r = runnerOf(
          {'review/spec/01-01': 2, 'review/spec/01-02': 1},
          skeptic: (s) => ++launches == 1
              ? verdicts(s, refuteAll: true)
              : AgentOutcome(
                  sessionId: s.sessionId,
                  subtype: 'error_max_turns',
                  usage: const Usage(input: 1, output: 1),
                ),
        );
        expect(await run(r), 1);
        expect(skeptics(r), hasLength(2));
        r.calls.clear();
        // The halt was a flake no file records: nothing changed, so RETRY.
        final again = runnerOf({
          'review/spec/01-01': 2,
          'review/spec/01-02': 1,
        });
        expect(await run(again, retry: true), 0);
        expect(
          [
            for (final s in again.calls)
              if (s.role != 'scribe' &&
                  s.env['AGENT_KEY']!.startsWith('review/'))
                s.env['AGENT_KEY'],
          ],
          ['review/spec/01-02-skeptic', 'review/quality/B1'],
        );
      },
    );

    test('an old state file with no source is challenged one finding per '
        'launch', () async {
      var launches = 0;
      final r = runnerOf(
        {'review/spec/01-01': 2},
        skeptic: (s) => ++launches == 1
            ? AgentOutcome(
                sessionId: s.sessionId,
                subtype: 'error_max_turns',
                usage: const Usage(input: 1, output: 1),
              )
            : verdicts(s, refuteAll: true),
      );
      expect(await run(r), 1);
      final file = File(paths.review('01', 'spec'));
      final old = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
      for (final f in (old['findings']! as List).cast<Map<String, Object?>>()) {
        f.remove('source');
      }
      file.writeAsStringSync(jsonEncode(old));
      r.calls.clear();
      expect(await run(r, retry: true), 0);
      final launched = skeptics(r);
      expect(
        [for (final s in launched) s.env['AGENT_KEY']],
        ['review/spec/S1-skeptic', 'review/spec/S2-skeptic'],
      );
      expect(
        [for (final s in launched) findingIds(s)],
        [
          ['S1'],
          ['S2'],
        ],
      );
    });
  });
}
