import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/orchestrator/claude.dart';
import 'package:agentctl/src/orchestrator/ledger.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:path/path.dart' as p;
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
    'confirmed review findings are posted and fixed by one fixer run',
    () async {
      var reviewed = false;
      final runner = FakeRunner((spec) {
        if (spec.role == 'spec-reviewer' && !reviewed) {
          reviewed = true;
          return result(spec, {
            'findings': [
              {
                'title': 'off by one',
                'file': 'packages/demo/lib/demo.dart',
                'line': 1,
                'category': 'correctness',
                'package': 'packages/demo',
                'body': 'b',
                'spec_ref': 'A1',
              },
              {
                'title': 'imagined',
                'file': 'packages/demo/lib/demo.dart',
                'line': 1,
                'category': 'correctness',
                'package': 'packages/demo',
                'body': 'b',
                'spec_ref': '',
              },
            ],
          });
        }
        if (spec.role == 'skeptic') {
          return verdicts(spec, refute: {'S2'});
        }
        return defaultAgent(f, spec);
      });
      final gh = FakeGitHub();
      final gates = FakeGates();
      expect(
        await chainRun(f, paths, runner: runner, gates: gates, gh: gh).run(),
        0,
      );
      final commits = await chainCommits(f);
      final review = [
        for (final c in commits)
          if (c.review == 'spec') '${c.phase} ${c.finding ?? ''}'.trim(),
      ];
      expect(review, ['review-fix S1', 'review']);
      expect(gh.events, contains('review 1'));
      expect(gates.calls, contains(startsWith('quick topic --since=')));
    },
  );

  test('a correctness finding in a test file asks for no new test', () async {
    var reviewed = false;
    final runner = FakeRunner((spec) {
      if (spec.role == 'spec-reviewer' && !reviewed) {
        reviewed = true;
        return result(spec, {
          'findings': [
            {
              'title': 'vacuous property',
              'file': 'packages/demo/test/demo_test.dart',
              'line': 1,
              'category': 'spec',
              'package': 'packages/demo',
              'body': 'b',
              'spec_ref': 'A1',
            },
          ],
        });
      }
      if (spec.role == 'skeptic') {
        return verdicts(spec);
      }
      return defaultAgent(f, spec);
    });
    final gates = FakeGates();
    expect(
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
      ).run(),
      0,
    );
    expect(
      gates.calls.where((c) => c.startsWith('quick ')),
      everyElement(isNot(contains('--require-new-test'))),
    );
    final fix = runner.calls.singleWhere(
      (s) => s.env['AGENT_KEY'] == 'review/spec/S1-fix',
    );
    expect(fix.role, 'fixer');
    final review = [
      for (final c in await chainCommits(f))
        if (c.review == 'spec') '${c.phase} ${c.finding ?? ''}'.trim(),
    ];
    expect(review, ['review-fix S1', 'review']);
  });

  group('review remediation', () {
    const secret = 'phc_FAKE0000apikey00000';

    Map<String, Object?> found(
      String title, {
      String category = 'convention',
      String file = 'packages/demo/lib/demo.dart',
      List<String>? removeTests,
    }) => {
      'title': title,
      'file': file,
      'line': 1,
      'category': category,
      'package': 'packages/demo',
      'body': 'b',
      'spec_ref': '',
      'remove_tests': ?removeTests,
    };

    /// The first spec review returns [findings]; the skeptic confirms every
    /// one; [other] plays the writers before [defaultAgent] does.
    FakeRunner runnerWith(
      List<Map<String, Object?>> findings, {
      AgentOutcome? Function(AgentSpec spec)? other,
    }) => FakeRunner((spec) {
      if (spec.role == 'spec-reviewer') {
        return result(spec, {
          'findings': spec.env['AGENT_KEY'] == 'review/spec/01-01'
              ? findings
              : <Object>[],
        });
      }
      if (spec.role == 'skeptic') return verdicts(spec);
      return other?.call(spec) ?? defaultAgent(f, spec);
    });

    Future<int> run(
      FakeRunner runner,
      FakeGates gates,
      FakeGitHub gh, {
      bool retry = false,
      List<String>? log,
    }) => chainRun(
      f,
      paths,
      runner: runner,
      gates: gates,
      gh: gh,
      retry: retry,
      log: log,
    ).run();

    List<AgentSpec> launches(FakeRunner r, String key) => [
      for (final s in r.calls)
        if (s.env['AGENT_KEY'] == key) s,
    ];

    Future<List<String>> specReview() async => [
      for (final c in await chainCommits(f))
        if (c.review == 'spec') '${c.phase} ${c.finding ?? ''}'.trim(),
    ];

    test('a correctness finding in lib/ goes to one fixer that must add a '
        'test', () async {
      final runner = runnerWith([found('off by one', category: 'correctness')]);
      final gates = FakeGates();
      expect(await run(runner, gates, FakeGitHub()), 0);
      final fix = launches(runner, 'review/spec/S1-fix');
      expect(fix.map((s) => s.role), ['fixer']);
      expect(
        runner.calls.where(
          (s) =>
              '${s.env['AGENT_KEY']}'.startsWith('review/') &&
              (s.role == 'test-writer' || s.role == 'implementer'),
        ),
        isEmpty,
      );
      expect(
        gates.calls,
        contains(
          matches(
            r'^quick topic --since=[0-9a-f]+ '
            r'--require-new-test=packages/demo$',
          ),
        ),
      );
      expect(
        fix.single.prompt,
        contains(
          'Add or strengthen a test that fails without your fix and passes '
          'with it',
        ),
      );
      expect(await specReview(), ['review-fix S1', 'review']);
    });

    test('a convention finding is not asked for a new test', () async {
      final gates = FakeGates();
      expect(await run(runnerWith([found('naming')]), gates, FakeGitHub()), 0);
      final quick = gates.calls.where((c) => c.startsWith('quick '));
      expect(quick, isNotEmpty);
      expect(quick, everyElement(isNot(contains('--require-new-test'))));
    });

    test('a finding with remove_tests passes the names to the gate in a '
        'file the sandboxed gate can read', () async {
      const names = ['old case', 'packages/demo/test/old_test.dart'];
      final runner = runnerWith([
        found(
          'stale test',
          category: 'tests',
          file: 'packages/demo/test/old_test.dart',
          removeTests: names,
        ),
      ]);
      String? flag;
      Object? contents;
      final gates = FakeGates()
        ..onRun = (args) {
          if (args.first != 'quick') return;
          for (final a in args) {
            if (!a.startsWith('--allow-removed=')) continue;
            flag = a.substring('--allow-removed='.length);
            contents = jsonDecode(File(flag!).readAsStringSync());
          }
        };
      expect(await run(runner, gates, FakeGitHub()), 0);
      expect(flag, isNotNull, reason: 'the gate got --allow-removed');
      expect(contents, names);
      expect(
        p.isWithin(paths.binDir, flag!),
        isTrue,
        reason: 'in the state dir, where the gate sandbox mounts it read-only',
      );
      final brief = launches(runner, 'review/spec/S1-fix').single.prompt;
      expect(brief, contains('The gate allows removing exactly these tests'));
      for (final n in names) {
        expect(brief, contains(n));
      }
    });

    test('a finding without remove_tests gets no --allow-removed', () async {
      final gates = FakeGates();
      await run(runnerWith([found('naming')]), gates, FakeGitHub());
      expect(
        gates.calls.where((c) => c.startsWith('quick ')),
        everyElement(isNot(contains('--allow-removed'))),
      );
    });

    group('a finding that cannot be fixed by rung 2', () {
      test('is deferred: its work is discarded, the PR says so, the next '
          'finding is processed and the chain finishes', () async {
        final runner = runnerWith([found('hard one'), found('easy one')]);
        final gates = FakeGates()
          ..script['quick'] = [false, false, false, false];
        final gh = FakeGitHub();
        expect(await run(runner, gates, gh), 0);

        final hard = launches(runner, 'review/spec/S1-fix');
        expect(hard.map((s) => '${s.model} ${s.effort}'), [
          'sonnet low',
          'sonnet low',
          'sonnet medium',
          'sonnet medium',
        ]);
        expect(
          runner.calls.where((s) => s.role == 'diagnostician'),
          isEmpty,
          reason: 'a finding left to the reviewer is not worth an Opus run',
        );
        expect(launches(runner, 'review/spec/S2-fix'), hasLength(1));
        expect(await specReview(), [
          'review-defer S1',
          'review-fix S2',
          'review',
        ]);

        expect(await f.git(['status', '--porcelain']), isEmpty);
        final code = f.ws.read('packages/demo/lib/demo.dart');
        expect(code, isNot(contains('review/spec/S1-fix')));
        expect(code, contains('review/spec/S2-fix'));

        final reply = gh.replies.single;
        expect(reply.$1, 'S1');
        expect(reply.$2, contains('**Not fixed by the agent**'));
        expect(reply.$2, contains('Left for the reviewer.'));
        expect(reply.$2, contains('the gate still fails after the last rung'));

        final deferred = Ledger(paths.ledger('01'))
            .read()
            .where((r) => r['kind'] == 'deferred')
            .toList();
        expect(deferred, [allOf(containsPair('id', 'S1'), contains('reason'))]);

        final body = gh.prs['feat-topic--01']!.body;
        expect(body, contains('Deferred findings'));
        expect(body, contains('hard one'));
        expect(body, contains('packages/demo/lib/demo.dart'));
        expect(body, isNot(contains('easy one` | ')));
        expect(gh.events, contains('ready 1'));
        expect(
          gh.events,
          contains(allOf(contains('agent:ready'), contains('agent:deferred'))),
        );
      });

      test(
        'with nothing else to fix, runs no chain gate after the review',
        () async {
          final gates = FakeGates()
            ..script['quick'] = [false, false, false, false];
          expect(
            await run(runnerWith([found('hard one')]), gates, FakeGitHub()),
            0,
          );
          expect(
            gates.calls.where((c) => c.startsWith('chain-gate ')),
            hasLength(1),
          );
        },
      );

      test('is not attempted again by a re-run', () async {
        var halt = true;
        final runner = runnerWith(
          [found('hard one'), found('easy one')],
          other: (spec) {
            if (spec.env['AGENT_KEY'] == 'review/spec/S2-fix' && halt) {
              f.write('docs/oops.md', 'x\n');
            }
            return null;
          },
        );
        final gates = FakeGates()
          ..script['quick'] = [false, false, false, false];
        expect(await run(runner, gates, FakeGitHub()), 1);
        expect((await specReview()), ['review-defer S1']);

        halt = false;
        f.delete('docs/oops.md');
        await f.git(['checkout', '--', '.']);
        runner.calls.clear();
        expect(await run(runner, gates, FakeGitHub(), retry: true), 0);
        expect(launches(runner, 'review/spec/S1-fix'), isEmpty);
        expect(launches(runner, 'review/spec/S2-fix'), hasLength(1));
        expect(await specReview(), [
          'review-defer S1',
          'review-fix S2',
          'review',
        ]);
      });

      test('two agents disputing the gate in a row defer it too', () async {
        final runner = runnerWith(
          [found('contested')],
          other: (spec) => spec.role == 'fixer'
              ? result(spec, {
                  'status': 'test_dispute',
                  'summary': 'the gate is wrong',
                  'notes': 'n',
                })
              : null,
        );
        final gates = FakeGates()..script['quick'] = [false, false];
        final gh = FakeGitHub();
        expect(await run(runner, gates, gh), 0);
        expect(launches(runner, 'review/spec/S1-fix'), hasLength(2));
        expect(await specReview(), ['review-defer S1', 'review']);
        expect(gh.replies.single.$2, contains('dispute the gate'));
      });

      test('a reply that cannot be sent does not fail the chain', () async {
        final gates = FakeGates()
          ..script['quick'] = [false, false, false, false];
        final gh = FakeGitHub()..failures['replyToFinding'] = 1000;
        expect(await run(runnerWith([found('hard one')]), gates, gh), 0);
        expect(await specReview(), ['review-defer S1', 'review']);
        expect(gh.prs['feat-topic--01']!.body, contains('Deferred findings'));
      });
    });

    group('halts that are not deferred', () {
      test('a protected path written by a fixer still halts', () async {
        final runner = runnerWith(
          [found('naming')],
          other: (spec) {
            if (spec.role == 'fixer') f.write('docs/oops.md', 'x\n');
            return null;
          },
        );
        final gh = FakeGitHub();
        final log = <String>[];
        expect(await run(runner, FakeGates(), gh, log: log), 1);
        expect(log.join('\n'), contains('a protected path was modified'));
        expect(await specReview(), isNot(contains('review-defer S1')));
        expect(gh.replies, isEmpty);
        expect(
          File('${f.dir.path}/docs/oops.md').existsSync(),
          isTrue,
          reason: 'never discarded: a human must see it',
        );
      });

      test('a secret in a fixer\'s change still halts', () async {
        f.write('packages/core/env/.env.dev', 'POSTHOG_API_KEY=$secret\n');
        final runner = runnerWith(
          [found('naming')],
          other: (spec) {
            if (spec.role == 'fixer') {
              f.write('packages/demo/lib/leak.dart', "const k = '$secret';\n");
            }
            return null;
          },
        );
        final gh = FakeGitHub();
        expect(await run(runner, FakeGates(), gh), 1);
        expect(await specReview(), isNot(contains('review-defer S1')));
        expect(await specReview(), isNot(contains('review-fix S1')));
        expect(gh.replies, isEmpty);
        expect(f.ws.exists('packages/demo/lib/leak.dart'), isTrue);
      });

      test(
        'an infrastructure failure while a fixer works still halts',
        () async {
          final gh = FakeGitHub();
          final gates = FakeGates();
          final runner = runnerWith(
            [found('naming')],
            other: (spec) {
              if (spec.role == 'fixer') throw StateError('orchestrator bug');
              return null;
            },
          );
          expect(await run(runner, gates, gh), 3);
          expect(await specReview(), isNot(contains('review-defer S1')));
        },
      );
    });
  });
}
