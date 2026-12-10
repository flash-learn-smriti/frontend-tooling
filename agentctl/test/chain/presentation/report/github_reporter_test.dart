import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/review_state.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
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

class _LabelGitHub extends FakeGitHub {
  final List<String> added = <String>[];
  final List<String> removed = <String>[];

  @override
  Future<Either<Failure, Unit>> editPr(
    int number, {
    String? body,
    List<String> addLabels = const <String>[],
    List<String> removeLabels = const <String>[],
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

const String _kChecklist =
    '- [ ] [`01-01`](a)\n'
    '- [ ] [`01-02`](b)';

Finding _finding(String id, {bool deferred = false}) => Finding(
  id: id,
  data: <String, Object?>{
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
    final MockGitRepositoryInterface git = MockGitRepositoryInterface();
    for (final String name in <String>['chain-pr', 'cost-report']) {
      u.files.write(
        '/w/tool/agentctl/templates/$name.md',
        File('templates/$name.md').readAsStringSync(),
      );
    }
    u.store.update(
      (RunState s) => s.copyWith(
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
      body: _kChecklist,
    );
    when(() => git.out(<String>['remote', 'get-url', 'origin']))
        .thenAnswer((_) async => right('git@github.com:owner/repo.git'));
    final Repo repo = Repo(
      u.ws,
      environment: const <String, String>{},
      git: git,
    );
    final RunRecords records = RunRecords(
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

  void saveReview(List<Finding> findings, {String stage = 'quality'}) =>
      writeAtomic(
        u.paths.review('01', stage),
        jsonEncode(ReviewState(findings: findings).toJson()),
        files: u.files,
      );

  setUp(build);

  test('syncGitHub ready for review ticks steps and moves the chain issue card, not PR (A16)', () async {
    final FakeBoard board = FakeBoard();
    build(RunUnit(board: board));
    u
      ..commit('aaaaaaaa1', '01-01', 'done')
      ..commit('bbbbbbbb2', '01-02', 'done')
      ..commit('cccccccc3', '02-01', 'done', chain: '02');

    await reporter.syncGitHub('ready for review');

    expect(github.issues[11]!.body, '- [x] [`01-01`](a)\n- [x] [`01-02`](b)');
    expect(board.statuses, <int, BoardStatus>{11: BoardStatus.inReview});
    expect(board.statuses, isNot(contains(7)));
  });

  test('syncGitHub ready for review with a deferred finding swaps agent labels (A16)', () async {
    saveReview(<Finding>[_finding('F1', deferred: true)]);

    await reporter.syncGitHub('ready for review');

    expect(
      github.added,
      orderedEquals(<String>['agent:ready', 'agent:deferred']),
    );
    expect(
      github.removed,
      orderedEquals(<String>['agent:halted', 'agent:running']),
    );
  });

  test(
    'a deferred clone finding gets the label and is in the PR body',
    () async {
      saveReview(<Finding>[_finding('C1', deferred: true)], stage: 'clone');

      await reporter.syncGitHub('ready for review');
      final String body = await reporter.renderBody('ready for review');

      expect(github.added, contains('agent:deferred'));
      expect(body, contains('**Clone check:** 1 confirmed'));
      expect(body.split('Deferred findings').last, contains('title C1'));
    },
  );

  test('renderBody lists a deferred finding under Deferred findings, not fixed ones (A16)', () async {
    saveReview(<Finding>[_finding('F1', deferred: true), _finding('F2')]);

    final String body = await reporter.renderBody('ready for review');

    final String section = body.split('Deferred findings').last;
    expect(section, contains('title F1'));
    expect(section, contains('`packages/demo/lib/F1.dart:42`'));
    expect(section, contains('rung 2 could not fix it'));
    expect(section, isNot(contains('| F2 |')));
    expect(section, isNot(contains('| title F2 |')));
  });

  test("renderBody says 'Closes #11' for chain issue 11 and carries the "
      'stack line (A16)', () async {
    final String body = await reporter.renderBody('running');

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

    expect(u.log, <String>['  (could not update the PR: network down)']);
    expect(u.files.exists(u.paths.needsSync), isTrue);
  });
}
