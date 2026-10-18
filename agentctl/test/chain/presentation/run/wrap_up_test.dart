import 'dart:io';

import 'package:agentctl/src/chain/presentation/chain_run.dart';
import 'package:agentctl/src/orchestrator/ledger.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:agentctl/src/orchestrator/repo.dart' show CommitScope, Halt;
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

  test(
    'wrap-up commits the run notes, halts of earlier runs included',
    () async {
      final gates = FakeGates()
        ..script['red'] = List.filled(10, false, growable: true);
      ChainRun run() => chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: gates,
        gh: FakeGitHub(),
      );
      expect(await run().run(), 1);
      await f.git(['add', '.']);
      await f.git([
        'commit',
        '-q',
        '-m',
        'fix by hand\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: human',
      ]);
      gates.script['red'] = [true];
      expect(await run().run(), 0);

      const runs = 'docs/specs/topic/runs';
      final wrapup = (await chainCommits(f)).last;
      expect(wrapup.phase, 'wrapup');
      expect(
        (await f.git(['show', '--name-only', '--format=', wrapup.sha]))
            .split('\n'),
        containsAll([
          '$runs/chain-01.md',
          '$runs/chain-01/01-01-red.md',
          '$runs/chain-01/halt-01-01-red.md',
          '$runs/assets/chain-01.jsonl',
        ]),
      );
      expect(
        f.ws.read('$runs/chain-01.md'),
        allOf(contains('gate_failures: 10'), contains('halts: 1')),
      );
    },
  );

  group('run telemetry', () {
    List<Map<String, Object?>> ledgerOf() => Ledger(paths.ledger('01')).read();

    test('every run is bracketed by run_start and run_end', () async {
      final code = await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: FakeGates(),
        gh: FakeGitHub(),
      ).run();
      expect(code, 0);
      final kinds = [for (final r in ledgerOf()) r['kind']];
      expect(kinds.first, 'run_start');
      expect(kinds.last, 'run_end');
      expect(ledgerOf().last['exit'], 0);
      expect(kinds.where((k) => k == 'run_start'), hasLength(1));
    });

    test('the wrap-up note carries the launches, the gates and the run '
        'times', () async {
      await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: FakeGates(),
        gh: FakeGitHub(),
      ).run();
      final note = f.ws.read('docs/specs/topic/runs/chain-01.md');
      expect(
        note,
        allOf(
          contains('active_minutes:'),
          contains('tokens_cache_read:'),
          contains('## Launches'),
          contains('## Gates'),
          contains('| 01-01/red | test-writer |'),
        ),
      );
    });

    group('a halt', () {
      Future<(int, FakeGitHub)> halted() async {
        f.write(
          'docs/specs/topic/chains/01-first/01-01-a.md',
          stepFile(
            id: '01-01',
            extra:
                'goldens: [packages/demo/test/goldens/tile_golden_test.dart]\n',
          ),
        );
        await f.git(['commit', '-qam', 'goldens']);
        await f.git(['push', '-q', 'origin', 'feat-topic']);
        final gh = FakeGitHub();
        final code = await chainRun(
          f,
          paths,
          runner: FakeRunner((spec) {
            if (spec.role == 'implementer') {
              f.write('packages/demo/test/goldens/linux/tile.png', 'forced');
            }
            return defaultAgent(f, spec);
          }),
          gates: FakeGates(),
          gh: gh,
        ).run();
        return (code, gh);
      }

      test(
        'writes the run note to the state dir, which no commit holds',
        () async {
          final (code, _) = await halted();
          expect(code, 1);
          final note = File(paths.runNote('01'));
          expect(note.existsSync(), isTrue);
          expect(note.readAsStringSync(), contains('## Launches'));
          expect(ledgerOf().last, containsPair('exit', 1));
          expect(ledgerOf().last['kind'], 'run_end');
        },
      );

      test('posts the launches and gates in a collapsed block of the '
          'comment', () async {
        final (_, gh) = await halted();
        final comment = gh.posted.firstWhere((t) => t.contains('halted'));
        expect(comment, contains('<details>'));
        expect(comment, contains('| 01-01/red | test-writer |'));
      });
    });

    test(
      'a commit-scope halt of a phase with no step names the phase',
      () async {
        f.write('packages/demo/lib/stray.dart', 'x\n');
        final repo = repoFor(f.ws);
        await expectLater(
          repo.commit(
            subject: 's',
            trailers: {
              'Topic': 'topic',
              'Chain': '01',
              'Step': '',
              'Phase': 'review',
            },
            scope: CommitScope(allowed: (_) => false),
          ),
          throwsA(
            isA<Halt>()
                .having((h) => h.where, 'where', 'review')
                .having((h) => h.step, 'step', ''),
          ),
        );
      },
    );

    test('a golden two snap commits touch is linked once', () async {
      for (final (id, file) in [
        ('01-01', '01-01-a.md'),
        ('01-02', '01-02-b.md'),
      ]) {
        f.write(
          'docs/specs/topic/chains/01-first/$file',
          stepFile(
            id: id,
            extra:
                'goldens: [packages/demo/test/goldens/tile_golden_test.dart]\n',
          ),
        );
      }
      await f.git(['commit', '-qam', 'goldens']);
      await f.git(['push', '-q', 'origin', 'feat-topic']);
      var n = 0;
      final gates = FakeGates()
        ..onRun = (args) {
          if (args.first == 'snap') {
            f.write('packages/demo/test/goldens/linux/tile.png', 'v${n++}');
          }
        };
      final gh = FakeGitHub();
      await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: gates,
        gh: gh,
      ).run();
      final body = gh.posted.lastWhere((t) => t.contains('tile.png'));
      expect(
        RegExp(r'\[packages/demo/test/goldens/linux/tile\.png\]')
            .allMatches(body),
        hasLength(1),
      );
    });
  });
}
