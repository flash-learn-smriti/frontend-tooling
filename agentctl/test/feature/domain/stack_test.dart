import 'dart:io';

import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/stack.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart'
    show BoardStatus;
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/chain_run_harness.dart' show chainFixture;
import '../../support/fake_board.dart';
import '../../support/fake_github.dart';

void main() {
  const String url = 'https://pr/1';

  test('stackBase stacks on a ready previous chain (A9)', () {
    final ({String baseRef, String prBase}) base = stackBase(
      't',
      '02',
      const PullRequest(1, url, 'OPEN'),
    );
    expect(base.baseRef, 'origin/feat-t--01');
    expect(base.prBase, 'feat-t--01');
  });

  test(
    'stackBase uses the feature branch once the previous chain is merged',
    () {
      final ({String baseRef, String prBase}) base = stackBase(
        't',
        '02',
        const PullRequest(1, url, 'MERGED'),
      );
      expect(base.baseRef, 'origin/feat-t');
      expect(base.prBase, 'feat-t');
    },
  );

  test('stackBase refuses a draft previous chain with its URL (A10)', () {
    expect(
      () => stackBase(
        't',
        '02',
        const PullRequest(1, url, 'OPEN', isDraft: true),
      ),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          allOf(contains('chain 01 is not ready yet'), contains(url)),
        ),
      ),
    );
  });

  test('stackBase refuses a previous chain closed without merging (A13)', () {
    expect(
      () => stackBase('t', '02', const PullRequest(1, url, 'CLOSED')),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          allOf(contains('chain 01 was closed without merging'), contains(url)),
        ),
      ),
    );
  });

  test('stackBase names a missing previous PR', () {
    expect(
      () => stackBase('t', '02', null),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          contains('chain 01 has no PR yet'),
        ),
      ),
    );
  });

  group('restack', () {
    late Fixture f;
    late Directory origin;
    late FakeGitHub gh;
    late String sha01;
    late String sha02;

    Future<String> remote(String branch) =>
        f.git(<String>['rev-parse', 'origin/$branch']);

    Future<bool> isAncestor(String a, String b) async => (await f.ws.run(
      'git',
      <String>['merge-base', '--is-ancestor', a, b],
    )).ok;

    Future<List<String>> restackTopic({FakeBoard? board, String? running}) =>
        restack(
          f.ws,
          'topic',
          Plan.load(f.ws, 'topic'),
          gh,
          repo: repoFor(f.ws),
          board: board,
          running: running,
        );

    void prs({String lower = 'OPEN', String upper = 'OPEN'}) {
      gh.prs['feat-topic--01'] = PullRequest(
        1,
        'https://pr/1',
        lower,
        base: 'feat-topic',
        headOid: sha01,
      );
      gh.prs['feat-topic--02'] = PullRequest(
        2,
        'https://pr/2',
        upper,
        base: 'feat-topic--01',
        headOid: sha02,
      );
    }

    Future<void> mergeChain01() async {
      await f.git(<String>[
        'merge',
        '-q',
        '--no-ff',
        '-m',
        'Merge chain 01',
        'feat-topic--01',
      ]);
      await f.git(<String>['push', '-q', 'origin', 'feat-topic']);
    }

    Future<void> fixChain01(String file, String text) async {
      await f.git(<String>['switch', '-q', 'feat-topic--01']);
      f.write(file, text);
      await f.git(<String>['add', '.']);
      await f.git(<String>['commit', '-q', '-m', 'human fix on chain 01']);
      await f.git(<String>['push', '-q', 'origin', 'feat-topic--01']);
      await f.git(<String>['switch', '-q', 'feat-topic']);
    }

    setUp(() async {
      (f, origin) = await chainFixture();
      gh = FakeGitHub();
      f.write(
        'docs/specs/topic/chains/02-second/02-01-c.md',
        stepFile(id: '02-01'),
      );
      await f.git(<String>['add', '.']);
      await f.git(<String>['commit', '-q', '-m', 'plan chain 02']);
      await f.git(<String>['push', '-q', 'origin', 'feat-topic']);
      for (final (String branch, String file) in <(String, String)>[
        ('feat-topic--01', 'one.txt'),
        ('feat-topic--02', 'two.txt'),
      ]) {
        await f.git(<String>['switch', '-q', '-c', branch]);
        f.write(file, '$file\n');
        await f.git(<String>['add', '.']);
        await f.git(<String>['commit', '-q', '-m', 'work $file']);
        await f.git(<String>['push', '-q', '-u', 'origin', branch]);
        if (branch.endsWith('01')) {
          sha01 = await f.git(<String>['rev-parse', 'HEAD']);
        }
      }
      sha02 = await f.git(<String>['rev-parse', 'HEAD']);
      await f.git(<String>['switch', '-q', 'feat-topic']);
      prs();
    });
    tearDown(() {
      f.dispose();
      origin.deleteSync(recursive: true);
    });

    test(
      'a dirty tree blocks the merge but still lets chain 02 retarget',
      () async {
        await mergeChain01();
        prs(lower: 'MERGED');
        f.write('scratch.txt', 'x\n');

        expect(await restackTopic(running: 'feat-topic--99'), <String>[
          'chain 02: retargeted to feat-topic',
        ]);
        expect(gh.events, <String>['retarget 2 feat-topic']);
        expect(await remote('feat-topic--02'), sha02);
      },
    );

    test('a dirty tree refusal lists at most ten changes', () async {
      for (int i = 0; i < 11; i++) {
        f.write('scratch_$i.txt', 'x\n');
      }

      await expectLater(
        restackTopic(),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message.split('\n'),
            'lines',
            allOf(
              hasLength(11),
              predicate(
                (List<String> lines) =>
                    lines.first ==
                    'uncommitted changes — commit or discard them before '
                        'restacking:',
              ),
            ),
          ),
        ),
      );
    });

    test('a conflicting human fix names both chains in its refusal', () async {
      await fixChain01('two.txt', 'chain 01 fix\n');

      await expectLater(
        restackTopic(),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            'restack: merging chain 01 into chain 02 conflicts — resolve by '
                'hand with an Agent-Phase: human commit, then re-run',
          ),
        ),
      );
    });

    test(
      'a missing chain 01 PR skips the pair without touching chain 02',
      () async {
        await fixChain01('fix.txt', 'fix\n');
        gh.prs.remove('feat-topic--01');

        expect(await restackTopic(), isEmpty);
        expect(await remote('feat-topic--02'), sha02);
        expect(gh.events, isEmpty);
      },
    );

    test('a running chain 02 gets no human fix merged in', () async {
      await fixChain01('fix.txt', 'fix\n');

      expect(await restackTopic(running: 'feat-topic--02'), isEmpty);
      expect(await remote('feat-topic--02'), sha02);
      expect(gh.prs['feat-topic--02']!.base, 'feat-topic--01');
    });

    test(
      'a chain 02 already based on the feature branch is only merged',
      () async {
        await mergeChain01();
        prs(lower: 'MERGED');
        gh.prs['feat-topic--02'] = PullRequest(
          2,
          'https://pr/2',
          'OPEN',
          base: 'feat-topic',
          headOid: sha02,
        );

        expect(await restackTopic(), <String>[
          'chain 02: merged origin/feat-topic',
        ]);
        expect(gh.events, isEmpty);
        await f.git(<String>['fetch', '-q', 'origin']);
        expect(
          await isAncestor('origin/feat-topic', await remote('feat-topic--02')),
          isTrue,
        );
      },
    );

    test('two merged chains with no chain issues change nothing', () async {
      await mergeChain01();
      prs(lower: 'MERGED', upper: 'MERGED');
      final FakeBoard board = FakeBoard();

      expect(await restackTopic(board: board), isEmpty);
      expect(gh.events, isEmpty);
      expect(board.statuses, isEmpty);
      expect(await remote('feat-topic--02'), sha02);
    });

    test(
      'a merged chain whose issue is already closed still goes to Done',
      () async {
        await mergeChain01();
        prs(lower: 'MERGED');
        gh.issuesByTitle['[topic] Chain 01'] = const Issue(11, 'u', 'CLOSED');
        final FakeBoard board = FakeBoard();

        await restackTopic(board: board);

        expect(gh.events, isNot(contains('close 11')));
        expect(board.statuses[11], BoardStatus.done);
      },
    );
  });

  group('featureRun', () {
    late Fixture f;
    late FakeGitHub gh;
    late FakeBoard board;
    late List<String> said;

    void pr(int chain, String state, {bool draft = false}) {
      final String tag = chain.toString().padLeft(2, '0');
      gh.prs['feat-topic--$tag'] = PullRequest(
        chain,
        'https://pr/$chain',
        state,
        isDraft: draft,
      );
    }

    setUp(() async {
      f = await Fixture.create();
      gh = FakeGitHub();
      board = FakeBoard();
      said = <String>[];
      for (final (int n, String name) in <(int, String)>[
        (2, 'second'),
        (3, 'third'),
      ]) {
        f.write(
          'docs/specs/topic/chains/0$n-$name/0$n-01-c.md',
          stepFile(id: '0$n-01'),
        );
      }
    });
    tearDown(() => f.dispose());

    test('a feature PR on another base is never marked ready', () async {
      gh.prs['feat-topic'] = const PullRequest(
        20,
        'https://pr/feat-topic',
        'OPEN',
        isDraft: true,
        base: 'main',
      );
      pr(1, 'MERGED');
      pr(2, 'OPEN');
      pr(3, 'OPEN');

      expect(
        await featureRun(
          f.ws,
          'topic',
          gh: gh,
          board: board,
          say: said.add,
          runChain: (int n) async => 0,
        ),
        0,
      );
      expect(gh.events, isNot(contains('ready 20')));
      expect(board.events, isEmpty);
      expect(said, isEmpty);
    });

    test('an infrastructure exit names the chain it retries', () async {
      final List<int> codes = <int>[3, 0];
      final List<int> ran = <int>[];

      expect(
        await featureRun(
          f.ws,
          'topic',
          gh: gh,
          board: board,
          say: said.add,
          runChain: (int n) async {
            ran.add(n);
            final int rc = codes.isEmpty ? 0 : codes.removeAt(0);
            if (rc == 0) {
              pr(n, 'OPEN');
            }
            return rc;
          },
        ),
        0,
      );
      expect(ran, <int>[1, 1, 2, 3]);
      expect(said, <String>[
        'chain 01 stopped on infrastructure; running it again',
      ]);
    });
  });
}
