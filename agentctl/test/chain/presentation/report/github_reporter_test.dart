import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/review_state.dart';
import 'package:agentctl/src/chain/presentation/report/github_reporter.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';
import 'package:agentctl/src/chain/presentation/run/run_support.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart'
    show BoardStatus;
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/fake_board.dart';
import '../../../support/fake_github.dart';
import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

/// A [FakeGitHub] that also keeps the labels each PR edit added and removed.
class _LabelGitHub extends FakeGitHub {
  final added = <String>[];
  final removed = <String>[];

  @override
  Future<Either<Failure, Unit>> editPr(
    int number, {
    String? body,
    List<String> addLabels = const [],
    List<String> removeLabels = const [],
    String? base,
  }) {
    added.addAll(addLabels);
    removed.addAll(removeLabels);
    return super.editPr(
      number,
      body: body,
      addLabels: addLabels,
      removeLabels: removeLabels,
      base: base,
    );
  }
}

const _checklist =
    '- [ ] [`01-01`](a)\n'
    '- [ ] [`01-02`](b)';

Finding _finding(String id, {bool deferred = false}) => Finding(
  id: id,
  data: {
    'title': 'title $id',
    'file': 'packages/demo/lib/$id.dart',
    'line': 42,
    'category': 'correctness',
  },
  deferred: deferred,
  deferReason: deferred ? 'rung 2 could not fix it' : '',
);

void main() {
  late RunUnit u;
  late _LabelGitHub github;
  late GitHubReporter reporter;

  void build([RunUnit? unit]) {
    u = unit ?? RunUnit();
    github = _LabelGitHub();
    final git = MockGitRepositoryInterface();
    for (final name in ['chain-pr', 'cost-report']) {
      u.files.write(
        '/w/tool/agentctl/templates/$name.md',
        File('templates/$name.md').readAsStringSync(),
      );
    }
    u.store.update(
      (s) => s.copyWith(
        pr: const PullRequest(7, 'https://pr/7', 'OPEN'),
        chainIssue: const Issue(11, 'https://issue/11', 'OPEN'),
        stackLine: 'Targets `feat-topic` · feature PR #20',
      ),
    );
    github.prs['feat-topic--01'] = const PullRequest(
      7,
      'https://pr/7',
      'OPEN',
      isDraft: true,
    );
    github.issues[11] = const Issue(
      11,
      'https://issue/11',
      'OPEN',
      body: _checklist,
    );
    when(() => git.out(['remote', 'get-url', 'origin']))
        .thenAnswer((_) async => right('git@github.com:owner/repo.git'));
    final repo = Repo(u.ws, environment: const {}, git: git);
    final records = RunRecords(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      paths: u.paths,
      clock: u.clock,
    );
    reporter = GitHubReporter(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      paths: u.paths,
      git: git,
      repo: repo,
      ledger: u.ledger,
      github: github,
      status: u.status,
      clock: u.clock,
      support: RunSupport(
        ctx: u.ctx,
        store: u.store,
        ws: u.ws,
        paths: u.paths,
        repo: repo,
        infra: InfraRetry(clock: u.clock),
        status: u.status,
        clock: u.clock,
      ),
      records: records,
    );
  }

  void saveReview(List<Finding> findings) => writeAtomic(
    u.paths.review('01', 'quality'),
    jsonEncode(ReviewState(findings: findings).toJson()),
    files: u.files,
  );

  setUp(build);

  test('syncGitHub ready for review ticks this chain\'s done steps in the '
      'chain issue and moves that issue\'s card to In review, never the '
      'PR\'s (A16)', () async {
    final board = FakeBoard();
    build(RunUnit(board: board));
    u
      ..commit('aaaaaaaa1', '01-01', 'done')
      ..commit('bbbbbbbb2', '01-02', 'done')
      ..commit('cccccccc3', '02-01', 'done', chain: '02');

    await reporter.syncGitHub('ready for review');

    expect(github.issues[11]!.body, '- [x] [`01-01`](a)\n- [x] [`01-02`](b)');
    expect(board.statuses, {11: BoardStatus.inReview});
    expect(board.statuses, isNot(contains(7)));
  });

  test(
    'syncGitHub ready for review with a deferred finding adds agent:ready '
    'and agent:deferred and removes agent:running and agent:halted (A16)',
    () async {
      saveReview([_finding('F1', deferred: true)]);

      await reporter.syncGitHub('ready for review');

      expect(github.added, unorderedEquals(['agent:ready', 'agent:deferred']));
      expect(
        github.removed,
        unorderedEquals(['agent:halted', 'agent:running']),
      );
    },
  );

  test(
    'renderBody lists a deferred finding under Deferred findings with its '
    'title, file and line and reason, and leaves a fixed one out (A16)',
    () async {
      saveReview([_finding('F1', deferred: true), _finding('F2')]);

      final body = await reporter.renderBody('ready for review');

      final section = body.split('Deferred findings').last;
      expect(section, contains('title F1'));
      expect(section, contains('`packages/demo/lib/F1.dart:42`'));
      expect(section, contains('rung 2 could not fix it'));
      expect(section, isNot(contains('| F2 |')));
      expect(section, isNot(contains('| title F2 |')));
    },
  );

  test('renderBody says \'Closes #11\' for chain issue 11 and carries the '
      'stack line (A16)', () async {
    final body = await reporter.renderBody('running');

    expect(body, contains('Closes #11'));
    expect(body, contains('Targets `feat-topic` · feature PR #20'));
  });

  test('with no board syncGitHub still ticks the checklist and deletes '
      'needs-sync (A16)', () async {
    u.commit('aaaaaaaa1', '01-01', 'done');
    u.files.write(u.paths.needsSync, '');

    await reporter.syncGitHub('ready for review');

    expect(github.issues[11]!.body, startsWith('- [x] [`01-01`](a)'));
    expect(u.files.exists(u.paths.needsSync), isFalse);
  });

  test('a failing PR edit is logged, writes needs-sync and does not throw '
      '(A16)', () async {
    github.failures['editPr'] = 10;

    await reporter.syncGitHub('running');

    expect(u.log, anyElement(contains('could not update the PR')));
    expect(u.files.exists(u.paths.needsSync), isTrue);
  });
}
