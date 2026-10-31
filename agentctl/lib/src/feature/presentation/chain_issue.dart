import '../../chain/domain/chain_titles.dart'
    show chainIssueTitle, titleOfChain;
import '../../core/failure_bridge.dart';
import '../../orchestrator/github.dart';
import '../../orchestrator/paths.dart';
import '../../orchestrator/templates.dart';
import '../../plan/domain/note_text.dart';
import '../../plan/domain/spec_notes.dart';
import '../../plan/domain/spec_text.dart';
import '../../spec.dart';
import '../../workspace.dart';
import '../domain/local_env.dart';

/// Opens [chain]'s sub-issue from the `chain-issue` template, assigned to
/// you; its links point at files on the feature branch.
Future<Issue> createChainIssue(
  Workspace ws,
  Plan plan,
  Chain chain,
  GitHub gh,
  int feature, {
  required RepoFor repoFor,
  String Function(String rel)? read,
}) async {
  final links = Links(
    await repoFor(ws).gitRepository
        .out(['remote', 'get-url', 'origin'])
        .orThrow(),
    featureBranch(plan.topic),
  );
  return gh
      .createIssue(
        title: chainIssueTitle(plan.topic, chain.tag, titleOfChain(chain)),
        body: Templates(ws, read: read).render('chain-issue', {
          'chain': chain.tag,
          'topic': plan.topic,
          'issue': '$feature',
          'chain_dir': chain.dir,
          'chain_dir_url': links.tree(chain.dir),
          'plan_url': links.blob('${plan.dir}/plan.md'),
          'requirements_url': links.blob(plan.requirements),
          'steps': [
            for (final s in chain.steps)
              '- [ ] [`${s.id}`](${links.blob(s.path)}) ${s.title}',
          ].join('\n'),
          'acceptance': chainAcceptance(ws, plan, chain),
        }),
        assignMe: true,
      )
      .orThrow();
}

/// The chain's acceptance examples: the bodies of the behaviour notes its
/// steps cite at format 4, the requirements.md bullets below it.
String chainAcceptance(Workspace ws, Plan plan, Chain chain) {
  final ids = {
    for (final s in chain.steps)
      if (ws.exists(s.path)) ...citedExamples(ws.read(s.path)),
  };
  if (plan.format < 4) return acceptanceLines(ws.read(plan.requirements), ids);
  return noteSections(notesWithIds(specNotes(ws, plan), ids));
}

class Links {
  Links(String remote, this.branch) : base = _repoUrl(remote);

  static String? _repoUrl(String remote) {
    final m = RegExp(r'github\.com[:/]([^/]+)/(.+?)(\.git)?$')
        .firstMatch(remote);
    return m == null ? null : 'https://github.com/${m[1]}/${m[2]}';
  }

  final String? base;
  final String branch;

  String blob(String path) => base == null ? path : '$base/blob/$branch/$path';
  String tree(String path) => base == null ? path : '$base/tree/$branch/$path';
}
