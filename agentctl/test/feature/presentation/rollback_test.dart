import 'dart:io';

import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/presentation/rollback.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/chain_run_harness.dart' show chainFixture;
import '../../support/fake_github.dart';

void main() {
  late Fixture f;
  late Directory origin;
  late FakeGitHub gh;
  late StatePaths state;
  late List<String> said;
  late String c1;
  late String c2;
  late String c3;

  Future<String> remote(String branch) =>
      f.git(<String>['rev-parse', 'origin/$branch']);

  Future<bool> refExists(String ref) async =>
      (await f.ws.run('git', <String>['rev-parse', '--verify', '-q', ref])).ok;

  Future<bool> pathExists(String ref, String path) async =>
      (await f.ws.run('git', <String>['cat-file', '-e', '$ref:$path'])).ok;

  Future<GateResult> roll(String step, {bool yes = true}) => rollback(
    f.ws,
    'topic',
    step,
    gh,
    said.add,
    yes: yes,
    repoFor: repoFor,
    state: state,
  );

  Future<void> commitStep(String subject, String step, String file) async {
    f.write(file, '$file\n');
    await f.git(<String>['add', '.']);
    await f.git(<String>[
      'commit',
      '-q',
      '-m',
      subject,
      '-m',
      'Agent-Topic: topic\nAgent-Chain: 01\nAgent-Step: $step',
    ]);
  }

  setUp(() async {
    (f, origin) = await chainFixture();
    gh = FakeGitHub();
    state = StatePaths(f.dir.path, files: f.ws.files);
    said = <String>[];
    await f.git(<String>['switch', '-q', '-c', 'feat-topic--01']);
    await commitStep('step one', '01-01', 'step1.txt');
    c1 = await f.git(<String>['rev-parse', 'HEAD']);
    await commitStep('step two', '01-02', 'step2.txt');
    c2 = await f.git(<String>['rev-parse', 'HEAD']);
    await commitStep('step two again', '01-02', 'step2b.txt');
    c3 = await f.git(<String>['rev-parse', 'HEAD']);
    await f.git(<String>['push', '-q', '-u', 'origin', 'feat-topic--01']);
    await f.git(<String>['switch', '-q', 'feat-topic']);
  });
  tearDown(() {
    f.dispose();
    origin.deleteSync(recursive: true);
  });

  test('refuses when the chain branch is not checked out', () async {
    await expectLater(
      roll('01-02'),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          'check out feat-topic--01 in the feature worktree first',
        ),
      ),
    );
    expect(await remote('feat-topic--01'), c3);
  });

  test('refuses to roll back over uncommitted changes', () async {
    await f.git(<String>['switch', '-q', 'feat-topic--01']);
    f.write('step1.txt', 'edited\n');

    await expectLater(
      roll('01-02'),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          'the tree is not clean',
        ),
      ),
    );
    expect(await f.git(<String>['rev-parse', 'HEAD']), c3);
  });

  test('names a step with no commits on the branch', () async {
    await f.git(<String>['switch', '-q', 'feat-topic--01']);

    await expectLater(
      roll('01-09'),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          'no commits for step 01-09 on feat-topic--01',
        ),
      ),
    );
  });

  test(
    'without YES lists the commits it would discard and resets nothing',
    () async {
      await f.git(<String>['switch', '-q', 'feat-topic--01']);

      final GateResult r = await roll('01-02', yes: false);

      expect(r.ok, isFalse);
      expect(r.summary, 're-run with YES=1 to do it');
      expect(said, <String>[
        'Rolling feat-topic--01 back to before 01-02. Discards:',
        '  ${c2.substring(0, 8)} step two',
        '  ${c3.substring(0, 8)} step two again',
      ]);
      expect(await f.git(<String>['rev-parse', 'HEAD']), c3);
      expect(await remote('feat-topic--01'), c3);
    },
  );

  test('with YES resets to before the first dropped step and force-pushes '
      'the branch', () async {
    await f.git(<String>['switch', '-q', 'feat-topic--01']);

    final GateResult r = await roll('01-02');

    expect(r.ok, isTrue);
    expect(
      r.summary,
      'feat-topic--01 reset before 01-02 (2 commits); re-run just chain',
    );
    expect(await f.git(<String>['rev-parse', 'HEAD']), c1);
    expect(await remote('feat-topic--01'), c1);
    expect(await pathExists('HEAD', 'step1.txt'), isTrue);
    expect(await pathExists('HEAD', 'step2.txt'), isFalse);
  });

  test('a merged chain with no commits for the step is refused', () async {
    gh.prs['feat-topic--01'] = PullRequest(
      1,
      'https://pr/1',
      'MERGED',
      base: 'feat-topic',
      head: 'feat-topic--01',
      headOid: c3,
    );

    await expectLater(
      roll('01-09'),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          'no commits for step 01-09 on origin/feat-topic--01',
        ),
      ),
    );
    expect(gh.events, isEmpty);
  });

  test(
    'a merged step without YES lists the commits and opens no revert',
    () async {
      gh.prs['feat-topic--01'] = PullRequest(
        1,
        'https://pr/1',
        'MERGED',
        base: 'feat-topic',
        head: 'feat-topic--01',
        headOid: c3,
      );

      final GateResult r = await roll('01-02', yes: false);

      expect(r.ok, isFalse);
      expect(r.summary, 're-run with YES=1 to do it');
      expect(said, <String>[
        'Reverting 2 commit(s) of 01-02 on a new branch revert-topic-01-02:',
        '  ${c2.substring(0, 8)} step two',
        '  ${c3.substring(0, 8)} step two again',
      ]);
      expect(gh.events.where((String e) => e.startsWith('createPr')), isEmpty);
      expect(await refExists('origin/revert-topic-01-02'), isFalse);
    },
  );

  test('a merged step with YES reverts its commits on a new branch and opens '
      'the revert PR', () async {
    gh.prs['feat-topic--01'] = PullRequest(
      1,
      'https://pr/1',
      'MERGED',
      base: 'feat-topic',
      head: 'feat-topic--01',
      headOid: c3,
    );
    await f.git(<String>['merge', '-q', '--squash', 'feat-topic--01']);
    await f.git(<String>['commit', '-q', '-m', 'chain 01 (squashed)']);
    await f.git(<String>['push', '-q', 'origin', 'feat-topic']);

    final GateResult r = await roll('01-02');

    expect(r.ok, isTrue);
    expect(r.summary, 'revert PR https://pr/revert-topic-01-02');
    expect(gh.prs['revert-topic-01-02']!.base, 'feat-topic');
    expect(
      gh.posted,
      contains(
        startsWith(
          'Reverts step `01-02` (chain 01, merged in https://pr/1), built '
          'from the kept branch `feat-topic--01`.',
        ),
      ),
    );
    expect(await pathExists('origin/revert-topic-01-02', 'step1.txt'), isTrue);
    expect(await pathExists('origin/revert-topic-01-02', 'step2.txt'), isFalse);
    expect(
      await pathExists('origin/revert-topic-01-02', 'step2b.txt'),
      isFalse,
    );
    expect(await f.git(<String>['branch', '--show-current']), 'feat-topic');
  });

  test('a merged step whose revert conflicts aborts the revert, switches back, '
      'deletes the revert branch and pushes nothing', () async {
    gh.prs['feat-topic--01'] = PullRequest(
      1,
      'https://pr/1',
      'MERGED',
      base: 'feat-topic',
      head: 'feat-topic--01',
      headOid: c3,
    );
    await f.git(<String>['merge', '-q', '--squash', 'feat-topic--01']);
    await f.git(<String>['commit', '-q', '-m', 'chain 01 (squashed)']);
    f.write('step2.txt', 'changed on feat-topic\n');
    await f.git(<String>['commit', '-q', '-am', 'edit step two']);
    await f.git(<String>['push', '-q', 'origin', 'feat-topic']);
    final String head = await f.git(<String>['rev-parse', 'HEAD']);
    final String heads = await f.git(<String>[
      'ls-remote',
      '--heads',
      'origin',
    ]);

    await expectLater(
      roll('01-02'),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          allOf(
            startsWith('the revert conflicts; revert by hand:\n'),
            contains('step2.txt'),
          ),
        ),
      ),
    );

    expect(await f.git(<String>['branch', '--show-current']), 'feat-topic');
    expect(await refExists('revert-topic-01-02'), isFalse);
    expect(await refExists('REVERT_HEAD'), isFalse);
    expect(await f.git(<String>['status', '--porcelain']), isEmpty);
    expect(await f.git(<String>['rev-parse', 'HEAD']), head);
    expect(await f.git(<String>['ls-remote', '--heads', 'origin']), heads);
    expect(gh.events, isEmpty);
  });

  test(
    'refuses to roll back a chain while a higher local chain exists',
    () async {
      await f.git(<String>['switch', '-q', 'feat-topic--01']);
      await f.git(<String>['branch', 'feat-topic--02']);

      await expectLater(
        roll('01-02'),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            'cannot roll back feat-topic--01 while feat-topic--02 exists — '
                'a reset would strand the chains stacked on it',
          ),
        ),
      );
      expect(await f.git(<String>['rev-parse', 'HEAD']), c3);
      expect(await remote('feat-topic--01'), c3);
    },
  );

  test('refuses to roll back a chain while a higher chain exists only on the '
      'remote', () async {
    await f.git(<String>['switch', '-q', 'feat-topic--01']);
    await f.git(<String>[
      'push',
      '-q',
      'origin',
      'feat-topic--01:refs/heads/feat-topic--02',
    ]);

    await expectLater(
      roll('01-02'),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          'cannot roll back feat-topic--01 while origin/feat-topic--02 exists — '
              'a reset would strand the chains stacked on it',
        ),
      ),
    );
    expect(await remote('feat-topic--01'), c3);
  });

  test('a lower chain does not block the rollback', () async {
    await f.git(<String>['switch', '-q', 'feat-topic--01']);
    await f.git(<String>['branch', 'feat-topic--00']);

    final GateResult r = await roll('01-02');

    expect(r.ok, isTrue);
    expect(await f.git(<String>['rev-parse', 'HEAD']), c1);
  });

  test('a merged step with YES over uncommitted changes is refused before any '
      'revert branch is made', () async {
    gh.prs['feat-topic--01'] = PullRequest(
      1,
      'https://pr/1',
      'MERGED',
      base: 'feat-topic',
      head: 'feat-topic--01',
      headOid: c3,
    );
    f.write('scratch.txt', 'x\n');

    await expectLater(
      roll('01-02'),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          'the tree is not clean',
        ),
      ),
    );

    expect(await f.git(<String>['branch', '--show-current']), 'feat-topic');
    expect(await refExists('revert-topic-01-02'), isFalse);
    expect(f.ws.exists('scratch.txt'), isTrue);
    expect(gh.events, isEmpty);
  });
}
