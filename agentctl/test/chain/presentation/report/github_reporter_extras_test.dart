import 'dart:io';

import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/presentation/report/github_reporter.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';
import 'package:agentctl/src/chain/presentation/run/run_support.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/fake_github.dart';
import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

const _golden = 'packages/demo/test/goldens/linux/a.png';

void main() {
  late RunUnit u;
  late FakeGitHub github;
  late MockGitRepositoryInterface git;
  late GitHubReporter reporter;

  setUp(() {
    u = RunUnit();
    github = FakeGitHub();
    git = MockGitRepositoryInterface();
    for (final name in ['chain-pr', 'cost-report']) {
      u.files.write(
        '/w/tool/agentctl/templates/$name.md',
        File('templates/$name.md').readAsStringSync(),
      );
    }
    u.store.update(
      (s) => s.copyWith(pr: const PullRequest(7, 'https://pr/7', 'OPEN')),
    );
    github.prs['feat-topic--01'] = const PullRequest(
      7,
      'https://pr/7',
      'OPEN',
      isDraft: true,
    );
    when(() => git.out(['remote', 'get-url', 'origin']))
        .thenAnswer((_) async => right('git@github.com:owner/repo.git'));
    when(() => git.out(any(that: contains('diff-tree'))))
        .thenAnswer((_) async => right(_golden));
    final repo = Repo(u.ws, environment: const {}, git: git);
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
      records: RunRecords(
        ctx: u.ctx,
        store: u.store,
        ws: u.ws,
        paths: u.paths,
        clock: u.clock,
      ),
    );
  });

  test('an overridden unit adds agent:overridden and a ## Overrides section '
      'naming the key and the reason to the PR body (A16)', () async {
    u.ledger.record(
      LedgerRow.override(key: '01-01/green', reason: 'flaky runner'),
    );

    await reporter.syncGitHub('running');

    final labels = github.events.where((e) => e.startsWith('labels'));
    expect(labels, hasLength(1));
    expect(labels.single, contains('agent:overridden'));
    expect(labels.single, contains('agent:running'));
    expect(github.posted, hasLength(1));
    final body = github.posted.single;
    expect(body, contains('## Overrides'));
    expect(body, contains('`01-01/green`: flaky runner'));
  });

  test('goldenLinks lists a golden image two snap commits touched once '
      '(A16)', () async {
    u
      ..commit('aaaaaaaa1', '01-01', 'snap')
      ..commit('bbbbbbbb2', '01-02', 'snap');

    final links = await reporter.goldenLinks();

    expect(links, [
      '[$_golden](https://github.com/owner/repo/blob/${u.ctx.branch}/$_golden)',
    ]);
  });
}
