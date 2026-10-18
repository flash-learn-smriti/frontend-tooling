import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/orchestrator/ledger.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:agentctl/src/orchestrator/roles.dart'
    show lessonsFileCap, lessonsPath;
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

  List<Map<String, Object?>> ledgerOf() => Ledger(paths.ledger('01')).read();

  group('lessons', () {
    void seedDispute() => File(paths.disputes).writeAsStringSync(
      jsonEncode({
        '01': {
          '01-01': [
            {
              'dispute': {'claim': 'c'},
              'ruling': {'verdict': 'test_wrong', 'reasoning': 'r'},
            },
          ],
        },
      }),
    );

    test('an entry for an unknown audience is dropped on the ledger, not '
        'silently', () async {
      seedDispute();
      await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) {
          if (spec.role == 'lesson-scribe') {
            return result(spec, {
              'entries': [
                {
                  'audience': 'nobody',
                  'tag': 'general',
                  'what_went_wrong': 'a',
                  'rule': 'b',
                },
                {
                  'audience': 'implementer',
                  'tag': 'general',
                  'what_went_wrong': 'c',
                  'rule': 'd',
                },
              ],
            });
          }
          return defaultAgent(f, spec);
        }),
        gates: FakeGates(),
        gh: FakeGitHub(),
      ).run();
      final dropped = ledgerOf().where((r) => r['kind'] == 'lesson_dropped');
      expect(dropped, hasLength(1));
      expect(dropped.single['reason'], contains('nobody'));
      expect(f.ws.read('docs/lessons/implementer.md'), contains('**Rule:** d'));
    });

    test('a merge agent runs before any lessons file is written', () async {
      seedDispute();
      f.write(
        lessonsPath('implementer'),
        '# Lessons: implementer\n'
        '${[for (var i = 0; i < lessonsFileCap; i++) '- **2026-01-01** · [general] w$i. **Rule:** r$i.'].join('\n')}\n',
      );
      await f.git(['add', '-A']);
      await f.git(['commit', '-q', '-m', 'lessons at cap']);
      await f.git(['push', '-q', 'origin', 'feat-topic']);
      Map<String, Object?> entry(String audience) => {
        'audience': audience,
        'tag': 'general',
        'what_went_wrong': 'w',
        'rule': 'new $audience rule',
      };
      await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) {
          if (spec.role == 'lesson-scribe') {
            return result(spec, {
              'entries': [entry('planner'), entry('implementer')],
            });
          }
          if (spec.env['AGENT_KEY'] == 'wrapup/lessons-merge') {
            return result(spec, {
              'text': '- **2026-01-01** · [general] merged. **Rule:** m.',
            });
          }
          return defaultAgent(f, spec);
        }),
        gates: FakeGates(),
        gh: FakeGitHub(),
      ).run();
      expect(ledgerOf().where((r) => r['kind'] == 'halt'), isEmpty);
      expect(f.ws.read(lessonsPath('planner')), contains('new planner rule'));
      expect(f.ws.read(lessonsPath('implementer')), contains('**Rule:** m.'));
      expect(f.ws.read(lessonsPath('planner')), contains('[topic chain 01]'));
    });

    test('nothing to learn launches no scribe', () async {
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
      ).run();
      expect(
        runner.calls.where((c) => c.env['AGENT_KEY'] == 'wrapup/lessons'),
        isEmpty,
      );
    });
  });
}
