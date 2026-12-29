import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/presentation/report/github_reporter.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:injectable/injectable.dart';

// quality-ignore: dependency-fan-out — defect issues need the template repository, the GitHub client and reporter labels and blob links, each used by both issue kinds
@LazySingleton(scope: 'run')
class SpecIssues with RunAccess {
  SpecIssues({
    required this.ctx,
    required this.store,
    required this.repo,
    required this.github,
    required this.reporter,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Repo repo;
  final GitHubRepositoryInterface github;
  final GitHubReporter reporter;

  Future<void> openSpecDefect(
    Step s,
    Map<String, Object?> dispute,
    Map<String, Object?> verdict, {
    String notAmended = '',
  }) async {
    final Map<String, String> vars = await _vars(s, dispute, verdict);
    if (notAmended.isNotEmpty) {
      vars['authority'] =
          '${vars['authority']}\n\n**Not amended:** $notAmended';
    }
    await _open(
      body: repo.templates.render('spec-defect-issue', vars),
      title: '[$topic] Spec defect in ${s.id}: ${s.title}',
      labels: <String>['spec-defect'],
      what: 'spec-defect',
    );
  }

  Future<void> openAmended(
    Step s,
    Map<String, Object?> dispute,
    Map<String, Object?> verdict, {
    required String sha,
    required String summary,
  }) async {
    final Map<String, String> vars = await _vars(s, dispute, verdict);
    vars['sha'] = sha;
    vars['summary'] = summary;
    final String body = repo.templates.render('spec-amendment-issue', vars);
    await reporter.ensureLabel('amended');
    await _open(
      body: body,
      title: '[$topic] Spec amended in ${s.id}: ${s.title}',
      labels: <String>['spec-defect', 'amended'],
      what: 'amended',
    );
  }

  Future<Map<String, String>> _vars(
    Step s,
    Map<String, Object?> dispute,
    Map<String, Object?> verdict,
  ) async => <String, String>{
    'step': s.id,
    'chain': tag,
    'topic': topic,
    'reasoning': '${verdict['reasoning']}',
    'authority': '${verdict['authority']}',
    'instructions': '${verdict['instructions']}',
    'test_file': '${dispute['test_file'] ?? ''}',
    'case': '${dispute['case'] ?? ''}',
    'claim': '${dispute['claim'] ?? ''}',
    'spec_quote': '${dispute['spec_quote'] ?? ''}',
    'step_url': await reporter.blobUrl(s.path),
    'plan_url': await reporter.blobUrl('${plan.dir}/plan.md'),
    'requirements_url': await reporter.blobUrl(plan.requirements),
    'pr_url': pr?.url ?? '',
  };

  Future<void> _open({
    required String body,
    required String title,
    required List<String> labels,
    required String what,
  }) async {
    final Issue issue = await github
        .createIssue(title: title, body: body, labels: labels, assignMe: true)
        .orThrow();
    if (featureIssue != null) {
      await github.addSubIssue(featureIssue!, issue.number).orThrow();
    }
    log('  $what issue: ${issue.url}');
  }
}
