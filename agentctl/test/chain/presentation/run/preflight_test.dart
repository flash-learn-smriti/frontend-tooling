import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/chain/presentation/chain_run.dart';
import 'package:agentctl/src/config.dart' show Budgets;
import 'package:agentctl/src/orchestrator/github.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:agentctl/src/orchestrator/roles.dart' show ladder;
import 'package:agentctl/src/orchestrator/state_file.dart';
import 'package:agentctl/src/orchestrator/trusted_root.dart';
import 'package:agentctl/src/result.dart';
import 'package:agentctl/src/shell.dart';
import 'package:agentctl/src/workspace.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/chain_run_harness.dart';
import '../../../support/fake_github.dart';
import '../../../support/fake_runner.dart';
import '../../../support/recording_shell.dart';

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
    'run-chain refuses a human chain before any branch, PR or commit (A7)',
    () async {
      for (final (id, file) in [
        ('01-01', '01-01-a.md'),
        ('01-02', '01-02-b.md'),
      ]) {
        f.write(
          'docs/specs/topic/chains/01-first/$file',
          stepFile(id: id, extra: 'runner: human\n'),
        );
      }
      final head = await f.git(['rev-parse', 'HEAD']);
      final branches = await f.git(['branch', '--list']);
      final gh = FakeGitHub();
      await expectLater(
        chainRun(
          f,
          paths,
          runner: FakeRunner((spec) => defaultAgent(f, spec)),
          gates: FakeGates(),
          gh: gh,
        ).run(),
        throwsA(
          isA<GateError>().having(
            (e) => e.message,
            'message',
            'chain 01 is run by hand — follow its step files',
          ),
        ),
      );
      expect(gh.events, isEmpty);
      expect(await f.git(['branch', '--list']), branches);
      expect(await f.git(['rev-parse', 'HEAD']), head);
    },
  );

  group('a format 3 plan whose chain 01 bumped the pubspec', () {
    Future<void> planVersions(String to) async {
      await f.git(['push', '-q', 'origin', 'HEAD:dev']);
      f.write(
        'docs/specs/topic/plan.md',
        '${plan2.replaceFirst('format: 2', 'format: 3')}'
            '\n## Versions\n\n| Package | From | To | Step |\n'
            '| --- | --- | --- | --- |\n'
            '| demo | 0.1.0 | $to | 01-01 |\n',
      );
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile(id: '01-01', extra: 'version: $to\n'),
      );
      f.write(
        'packages/demo/pubspec.yaml',
        f.ws
            .read('packages/demo/pubspec.yaml')
            .replaceFirst('version: 0.1.0', 'version: 0.2.0'),
      );
      await f.git(['add', '-A']);
      await f.git(['commit', '-q', '-m', 'deps']);
      await f.git(['push', '-q', 'origin', 'feat-topic']);
    }

    Future<int> run() => chainRun(
      f,
      paths,
      runner: FakeRunner((spec) => defaultAgent(f, spec)),
      gates: FakeGates(),
      gh: FakeGitHub(),
    ).run();

    test("preflight accepts chain 01's version after chain 01 bumped the "
        'pubspec on the feature branch (A16)', () async {
      await planVersions('0.2.0');
      expect(await run(), 0);
    });

    test('preflight refuses a version that is not one step from the '
        'merge-base (A13, A16)', () async {
      await planVersions('0.3.0');
      await expectLater(
        run(),
        throwsA(
          isA<GateError>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('plan-check failed'),
              contains('not one step from 0.1.0'),
            ),
          ),
        ),
      );
    });
  });

  test('preflight asks GitHub for the chain PRs once', () async {
    final gh = FakeGitHub();
    await chainRun(
      f,
      paths,
      runner: FakeRunner((spec) => defaultAgent(f, spec)),
      gates: FakeGates(),
      gh: gh,
    ).run();

    final preflight = gh.calls.sublist(0, gh.calls.indexOf('createPr'));
    expect(preflight.where((c) => c == 'findPrs'), hasLength(1));
    expect(preflight, isNot(contains('findPr')));
  });

  group('stacked chains', () {
    Future<int> runChain02(FakeGitHub gh) => chainRun(
      f,
      paths,
      runner: FakeRunner((spec) => defaultAgent(f, spec)),
      gates: FakeGates(),
      gh: gh,
      chain: 2,
    ).run();

    test("chain 02 branches from chain 01's branch and its PR targets it while 01 is ready (A9)", () async {
      await stackedFixture(f);
      final gh = FakeGitHub()
        ..prs['feat-topic--01'] = const PullRequest(
          1,
          'https://pr/feat-topic--01',
          'OPEN',
          base: 'feat-topic',
        );
      expect(await runChain02(gh), 0);
      expect(
        await f.ws.run('git', [
          'merge-base',
          '--is-ancestor',
          'origin/feat-topic--01',
          'feat-topic--02',
        ]),
        isA<ProcResult>().having((r) => r.ok, 'ok', isTrue),
      );
      expect(gh.prs['feat-topic--02']!.base, 'feat-topic--01');
    });

    test(
      "chain 02 stops with chain 01's PR URL while 01 is a draft (A10)",
      () async {
        await stackedFixture(f);
        final gh = FakeGitHub()
          ..prs['feat-topic--01'] = const PullRequest(
            1,
            'https://pr/feat-topic--01',
            'OPEN',
            isDraft: true,
            base: 'feat-topic',
          );
        await expectLater(
          runChain02(gh),
          throwsA(
            isA<GateError>().having(
              (e) => e.message,
              'message',
              contains('https://pr/feat-topic--01'),
            ),
          ),
        );
        expect(await f.git(['branch', '--list', 'feat-topic--02']), isEmpty);
        expect(gh.events, isNot(contains('createPr feat-topic--02')));
      },
    );

    test("chain 02 preflight starts while the worktree is on chain 01's branch (A15)", () async {
      await stackedFixture(f);
      await f.git(['switch', '-q', 'feat-topic--01']);
      final gh = FakeGitHub()
        ..prs['feat-topic--01'] = const PullRequest(
          1,
          'https://pr/feat-topic--01',
          'OPEN',
          base: 'feat-topic',
        );
      expect(await runChain02(gh), 0);
      expect(
        await f.git(['rev-parse', '--abbrev-ref', 'HEAD']),
        'feat-topic--02',
      );
    });

    /// Chain 02 pushed on top of chain 01 with [message]; `feat-topic` is
    /// checked out afterwards.
    Future<void> pushChain02(String message) async {
      await f.git(['switch', '-q', '-c', 'feat-topic--02', 'feat-topic--01']);
      f.write('chain02.txt', 'two\n');
      await f.git(['add', '.']);
      await f.git(['commit', '-q', '-m', message]);
      await f.git(['push', '-q', '-u', 'origin', 'feat-topic--02']);
      await f.git(['switch', '-q', 'feat-topic']);
    }

    Future<void> fixChain01(String file) async {
      await f.git(['switch', '-q', 'feat-topic--01']);
      f.write(file, 'fix\n');
      await f.git(['add', '.']);
      await f.git(['commit', '-q', '-m', 'human fix on chain 01']);
      await f.git(['push', '-q', 'origin', 'feat-topic--01']);
      await f.git(['switch', '-q', 'feat-topic']);
    }

    FakeGitHub openChain01() => FakeGitHub()
      ..prs['feat-topic--01'] = const PullRequest(
        1,
        'https://pr/feat-topic--01',
        'OPEN',
        base: 'feat-topic',
      );

    test(
      'preflight restacks before branching and never force-pushes (A14)',
      () async {
        await stackedFixture(f);
        await pushChain02('chain 02 start');
        final before = await f.git(['rev-parse', 'origin/feat-topic--02']);
        await fixChain01('fix.txt');
        final fix = await f.git(['rev-parse', 'origin/feat-topic--01']);
        final log = <String>[];

        expect(
          await chainRun(
            f,
            paths,
            runner: FakeRunner((spec) => defaultAgent(f, spec)),
            gates: FakeGates(),
            gh: openChain01(),
            chain: 2,
            log: log,
          ).run(),
          0,
        );

        await f.git(['fetch', '-q', 'origin']);
        final pushed = 'origin/feat-topic--02';
        for (final ancestor in [before, fix]) {
          expect(
            (await f.ws.run('git', [
              'merge-base',
              '--is-ancestor',
              ancestor,
              pushed,
            ])).ok,
            isTrue,
            reason: '$ancestor is on chain 02 without a rewrite',
          );
        }
        expect(log.where((l) => l.contains('rebas')), isEmpty);
      },
    );

    test('a resumed chain gets no merge into its own branch mid-run; its retarget still happens', () async {
      await stackedFixture(f);
      await pushChain02(
        'red\n\nAgent-Topic: topic\nAgent-Chain: 02\nAgent-Step: 02-01\n'
        'Agent-Phase: red',
      );
      await f.git([
        'merge',
        '-q',
        '--no-ff',
        '-m',
        'Merge chain 01',
        'feat-topic--01',
      ]);
      await f.git(['push', '-q', 'origin', 'feat-topic']);
      final oid = await f.git(['rev-parse', 'origin/feat-topic--01']);
      final gh = FakeGitHub()
        ..prs['feat-topic--01'] = PullRequest(
          1,
          'https://pr/feat-topic--01',
          'MERGED',
          base: 'feat-topic',
          headOid: oid,
        )
        ..prs['feat-topic--02'] = const PullRequest(
          2,
          'https://pr/feat-topic--02',
          'OPEN',
          base: 'feat-topic--01',
        );
      final ok = await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: FakeGates(),
        gh: gh,
        chain: 2,
      ).preflight();

      expect(ok, isTrue);
      expect(gh.prs['feat-topic--02']!.base, 'feat-topic');
      expect(gh.events, contains('retarget 2 feat-topic'));
      expect(
        (await f.ws.run('git', [
          'merge-base',
          '--is-ancestor',
          'origin/feat-topic',
          'feat-topic--02',
        ])).ok,
        isFalse,
        reason: 'the feature branch is not merged into a started chain',
      );
    });

    test('a restack that changes agentctl asks for a restart first', () async {
      await stackedFixture(f);
      await pushChain02('chain 02 start');
      await fixChain01('tool/agentctl/lib/new.dart');
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      final gates = FakeGates();
      Future<int> run() => chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: openChain01(),
        chain: 2,
      ).run();

      expect(await run(), ChainRun.restartCode);
      expect(runner.calls, isEmpty);
      expect(gates.calls, isEmpty);
      expect(await f.git(['status', '--porcelain']), isEmpty);

      expect(await run(), 0, reason: 'nothing to restack the second time');
    });

    /// `origin/dev` at the feature branch, as the trusted root's merge-base.
    Future<String> pushDev() async {
      await f.git(['push', '-q', 'origin', 'feat-topic:refs/heads/dev']);
      await f.git(['fetch', '-q', 'origin']);
      return f.git(['rev-parse', 'origin/dev']);
    }

    Future<int> flaggedRun02(TrustedRoot root, {required bool flag}) async {
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: openChain01(),
        chain: 2,
        selfHosting: flag,
        root: flag ? root : null,
      ).run();
      if (code == ChainRun.restartCode) expect(runner.calls, isEmpty);
      return code;
    }

    test('under the flag preflight exits 75 when the merge-base moved away '
        'from the root ref (A9)', () async {
      await stackedFixture(f);
      await pushChain02('chain 02 start');
      await pushDev();
      final old = await f.git(['rev-parse', 'origin/feat-topic~1']);
      final log = <String>[];
      final code = await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: FakeGates(),
        gh: openChain01(),
        chain: 2,
        selfHosting: true,
        root: TrustedRoot(f.dir.path, old),
        log: log,
      ).run();

      expect(code, ChainRun.restartCode);
      expect(log.where((l) => l.contains('merge-base')), isNotEmpty);
      expect(log.join('\n'), contains(old));
    });

    test('under the flag a HEAD-only tool/agentctl change in preflight does '
        'not restart (A9)', () async {
      await stackedFixture(f);
      await pushChain02('chain 02 start');
      final base = await pushDev();
      await fixChain01('tool/agentctl/lib/new.dart');

      expect(await flaggedRun02(TrustedRoot(f.dir.path, base), flag: true), 0);
    });

    test('(guard) without the flag a HEAD tool/agentctl change in preflight '
        'still exits 75 (A28)', () async {
      await stackedFixture(f);
      await pushChain02('chain 02 start');
      final base = await pushDev();
      await fixChain01('tool/agentctl/lib/new.dart');

      expect(
        await flaggedRun02(TrustedRoot(f.dir.path, base), flag: false),
        ChainRun.restartCode,
      );
    });
  });

  test(
    'uncommitted changes without an interrupted phase stop preflight',
    () async {
      f.write('packages/demo/lib/demo.dart', 'int answer() => 7;\n');
      await expectLater(
        chainRun(
          f,
          paths,
          runner: FakeRunner((spec) => defaultAgent(f, spec)),
          gates: FakeGates(),
          gh: FakeGitHub(),
        ).run(),
        throwsA(predicate((e) => '$e'.contains('uncommitted changes'))),
      );
    },
  );

  group('halt memory', () {
    FakeGates failingRed() =>
        FakeGates()..script['red'] = List.filled(15, false, growable: true);

    Future<int> halted({FakeGates? gates, FakeRunner? runner}) => chainRun(
      f,
      paths,
      runner: runner ?? FakeRunner((spec) => defaultAgent(f, spec)),
      gates: gates ?? failingRed(),
      gh: FakeGitHub(),
    ).run();

    Map<String, Object?> haltFile() =>
        jsonDecode(File(paths.halt('01')).readAsStringSync())
            as Map<String, Object?>;

    Future<void> humanFix() async {
      await f.git(['add', '-A']);
      await f.git([
        'commit',
        '-q',
        '-m',
        'fix by hand\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: human',
      ]);
    }

    test('a halt is remembered with what it was about', () async {
      expect(await halted(), 1);
      final h = haltFile();
      expect(h['key'], '01-01/red');
      expect(h['where'], '01-01/red');
      expect(h['reason'], contains('after the last rung (rung 5)'));
      expect(h['exhausted'], isTrue);
      expect(h['head'], await f.git(['rev-parse', 'HEAD']));
      expect(h['report'], contains('Chain run halted'));
      expect(
        h['plan'],
        sha256OfText(f.ws.read('docs/specs/topic/chains/01-first/01-01-a.md')),
        reason: 'a step halt is pinned to its step file',
      );
      expect(h['tree'], matches(RegExp(r'^[0-9a-f]{64}$')));
    });

    test('a halt that is not a spent ladder is not exhausted', () async {
      final code = await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: FakeGates()..script['red'] = [false],
        gh: FakeGitHub(),
        budgets: const Budgets(phaseTokens: 100),
      ).run();
      expect(code, 1, reason: 'the second launch finds the budget spent');
      expect(haltFile()['reason'], contains('step too big'));
      expect(haltFile()['exhausted'], isFalse);
    });

    test('a re-run with nothing changed stops at once, for free', () async {
      expect(await halted(), 1);
      final head = await f.git(['rev-parse', 'HEAD']);
      final status = await f.git(['status', '--porcelain']);
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      final gates = FakeGates();
      final gh = FakeGitHub();
      final log = <String>[];
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: gh,
        log: log,
      ).run();
      expect(code, 1);
      expect(runner.calls, isEmpty);
      expect(gates.calls, isEmpty);
      expect(gh.calls, isEmpty);
      expect(gh.events, isEmpty);
      expect(
        log.join('\n'),
        allOf(
          contains('Chain run halted'),
          contains('nothing changed since this halt'),
          contains('RETRY=1'),
        ),
      );
      expect(await f.git(['rev-parse', 'HEAD']), head);
      expect(await f.git(['status', '--porcelain']), status);
      expect(File(paths.halt('01')).existsSync(), isTrue, reason: 'kept');
    });

    test('a commit after the halt clears it and the gate runs', () async {
      expect(await halted(), 1);
      await humanFix();
      final gates = FakeGates();
      expect(await halted(gates: gates), 0);
      expect(gates.calls.first, 'red topic 01-01');
      expect(File(paths.halt('01')).existsSync(), isFalse);
    });

    test('an edit to a file the halt left dirty is a change', () async {
      expect(await halted(), 1);
      final dirty = (await f.git(['status', '--porcelain', '-uall']))
          .split('\n')
          .map((l) => l.substring(3))
          .first;
      f.write(dirty, '${f.ws.read(dirty)}// edited by a human\n');
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      final log = <String>[];
      await expectLater(
        chainRun(
          f,
          paths,
          runner: runner,
          gates: FakeGates(),
          gh: FakeGitHub(),
          log: log,
        ).run(),
        throwsA(isA<GateError>()),
        reason: 'past the halt memory, a dirty tree needs a commit',
      );
      expect(log.join('\n'), isNot(contains('nothing changed')));
      expect(File(paths.halt('01')).existsSync(), isTrue);
    });

    test('RETRY=1 runs again, and clears the halt', () async {
      expect(await halted(), 1);
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      final gates = FakeGates();
      expect(
        await chainRun(
          f,
          paths,
          runner: runner,
          gates: gates,
          gh: FakeGitHub(),
          retry: true,
        ).run(),
        0,
      );
      expect(File(paths.halt('01')).existsSync(), isFalse);
    });

    test(
      'RETRY=1 after a spent ladder launches once, at the last rung',
      () async {
        expect(await halted(), 1);
        final runner = FakeRunner((spec) => defaultAgent(f, spec));
        final gates = FakeGates()..script['red'] = [false];
        expect(
          await chainRun(
            f,
            paths,
            runner: runner,
            gates: gates,
            gh: FakeGitHub(),
            retry: true,
          ).run(),
          0,
        );
        final red = runner.calls.where(
          (s) => s.env['AGENT_KEY'] == '01-01/red',
        );
        expect(red, hasLength(1));
        expect(red.single.model, ladder.last.model);
        expect(red.single.effort, ladder.last.effort);
        expect(
          runner.calls.where((s) => s.role == 'diagnostician'),
          isEmpty,
          reason: 'the diagnosis of the first climb is not paid for again',
        );
        expect(
          red.single.prompt,
          contains('Work so far'),
          reason: 'the failed attempts left their work in the tree',
        );
        expect(gates.calls.take(2), ['red topic 01-01', 'red topic 01-01']);
      },
    );

    test(
      'RETRY=1 after a spent ladder runs no agent when the gate passes now',
      () async {
        expect(await halted(), 1);
        final runner = FakeRunner((spec) => defaultAgent(f, spec));
        expect(
          await chainRun(
            f,
            paths,
            runner: runner,
            gates: FakeGates(),
            gh: FakeGitHub(),
            retry: true,
          ).run(),
          0,
        );
        expect(
          runner.calls.where((s) => s.env['AGENT_KEY'] == '01-01/red'),
          isEmpty,
        );
      },
    );

    test('RETRY=1 over a commit starts the ladder from rung 1', () async {
      expect(await halted(), 1);
      await humanFix();
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      final gates = FakeGates()..script['red'] = [false, false];
      expect(
        await chainRun(
          f,
          paths,
          runner: runner,
          gates: gates,
          gh: FakeGitHub(),
          retry: true,
        ).run(),
        0,
      );
      final red = runner.calls.where((s) => s.env['AGENT_KEY'] == '01-01/red');
      expect(red.first.model, ladder.first.model);
    });

    test('the unit is retried once: a second halt is a new ladder', () async {
      expect(await halted(), 1);
      final gates = failingRed();
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      expect(
        await chainRun(
          f,
          paths,
          runner: runner,
          gates: gates,
          gh: FakeGitHub(),
          retry: true,
        ).run(),
        1,
      );
      expect(
        runner.calls.where((s) => s.env['AGENT_KEY'] == '01-01/red'),
        hasLength(1),
        reason: 'one last-rung launch',
      );
      expect(haltFile()['exhausted'], isTrue);
    });

    test('an infrastructure halt is not remembered', () async {
      final runner = FakeRunner((spec) {
        if (spec.role == 'test-writer') {
          throw const ProcessException('claude', [], 'killed');
        }
        return defaultAgent(f, spec);
      });
      expect(await halted(gates: FakeGates(), runner: runner), 3);
      expect(File(paths.halt('01')).existsSync(), isFalse);
    });

    test('a damaged halt file is set aside and the run goes on', () async {
      File(paths.halt('01'))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('{"key": "01-01/red", "he');
      expect(await halted(gates: FakeGates()), 0);
      expect(
        Directory(paths.dir).listSync().map((e) => p.basename(e.path)),
        contains(startsWith('halt-01.json.corrupt-')),
      );
    });

    test('a halt of another chain is left alone', () async {
      File(paths.halt('02'))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('{}');
      expect(await halted(gates: FakeGates()), 0);
      expect(File(paths.halt('02')).existsSync(), isTrue);
    });
  });

  group('the next unit of a format 3 plan whose 01-01 declares a version', () {
    Future<void> declareVersion() async {
      f.write(
        'docs/specs/topic/plan.md',
        '---\nformat: 3\n---\n'
            '| # | Topic | Decision |\n| --- | --- | --- |\n| D1 | x | y |\n\n'
            '## Versions\n\n| Package | From | To | Step |\n'
            '| --- | --- | --- | --- |\n'
            '| demo | 0.1.0 | 0.2.0 | 01-01 |\n',
      );
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile(id: '01-01', extra: 'version: 0.2.0\n'),
      );
      await f.git(['commit', '-qam', 'declare version']);
      await f.git(['push', '-q', 'origin', 'feat-topic']);
    }

    Future<String> nextLine() async {
      final log = <String>[];
      await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: FakeGates(),
        gh: FakeGitHub(),
        ws: Workspace(
          f.dir.path,
          RecordingShell(
            passThrough: (exe, args) =>
                !(args.isNotEmpty && args.first == 'pub'),
          ),
        ),
        log: log,
      ).run();
      return log
          .expand((l) => l.split('\n'))
          .firstWhere((l) => l.startsWith('  next: '));
    }

    test('preflight names 01-01/deps as the next unit of a step that '
        'declares version: (A5)', () async {
      await declareVersion();
      expect(await nextLine(), startsWith('  next: 01-01/deps'));
    });

    test(
      "preflight names 01-01/red once the step's deps commit exists (A5)",
      () async {
        await declareVersion();
        await f.git(['switch', '-q', '-c', 'feat-topic--01']);
        await f.git([
          'commit',
          '-q',
          '--allow-empty',
          '-m',
          'build: 01-01 deps and version',
          '-m',
          'Agent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\n'
              'Agent-Phase: deps',
        ]);
        expect(await nextLine(), startsWith('  next: 01-01/red'));
      },
    );
  });

  test(
    'preflight names 01-01/red for a step that declares neither (A4)',
    () async {
      final log = <String>[];
      await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: FakeGates(),
        gh: FakeGitHub(),
        log: log,
      ).run();
      final next = log
          .expand((l) => l.split('\n'))
          .firstWhere((l) => l.startsWith('  next: '));
      expect(next, startsWith('  next: 01-01/red'));
    },
  );
}
