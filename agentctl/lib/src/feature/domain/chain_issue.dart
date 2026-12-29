import 'package:agentctl/src/chain/domain/chain_titles.dart'
    show chainIssueTitle, titleOfChain;
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/feature/domain/local_env.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart'
    show Issue;
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/plan/domain/note_text.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_notes.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/templates.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

// quality-ignore: parameter-count — the GitHub port, repo factory and template reader are independent injected collaborators beside the issue's own data

Future<Issue> createChainIssue(
  Workspace ws,
  Plan plan,
  Chain chain,
  GitHubRepositoryInterface gh,
  int feature, {
  required RepoFor repoFor,
  String Function(String rel)? read,
}) async {
  final Links links = Links(
    await repoFor(ws).gitRepository
        .out(<String>['remote', 'get-url', 'origin'])
        .orThrow(),
    featureBranch(plan.topic),
  );
  return gh
      .createIssue(
        title: chainIssueTitle(plan.topic, chain.tag, titleOfChain(chain)),
        body: Templates(ws, read: read).render('chain-issue', <String, String>{
          'chain': chain.tag,
          'topic': plan.topic,
          'issue': '$feature',
          'chain_dir': chain.dir,
          'chain_dir_url': links.tree(chain.dir),
          'plan_url': links.blob('${plan.dir}/plan.md'),
          'requirements_url': links.blob(plan.requirements),
          'steps': <String>[
            for (final Step s in chain.steps)
              '- [ ] [`${s.id}`](${links.blob(s.path)}) ${s.title}',
          ].join('\n'),
          'acceptance': chainAcceptance(ws, plan, chain),
        }),
        assignMe: true,
      )
      .orThrow();
}

String chainAcceptance(Workspace ws, Plan plan, Chain chain) {
  final Set<String> ids = <String>{
    for (final Step s in chain.steps)
      if (ws.exists(s.path)) ...citedExamples(ws.read(s.path)),
  };
  if (plan.format < 4) {
    return acceptanceLines(ws.read(plan.requirements), ids);
  }
  return noteSections(notesWithIds(specNotes(ws, plan), ids));
}

class Links {
  Links(String remote, this.branch) : base = _repoUrl(remote);

  static String? _repoUrl(String remote) {
    final RegExpMatch? m = RegExp(r'github\.com[:/]([^/]+)/(.+?)(\.git)?$')
        .firstMatch(remote);
    return m == null ? null : 'https://github.com/${m[1]}/${m[2]}';
  }

  final String? base;
  final String branch;

  String blob(String path) => base == null ? path : '$base/blob/$branch/$path';
  String tree(String path) => base == null ? path : '$base/tree/$branch/$path';
}
