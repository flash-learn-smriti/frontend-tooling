import '../git.dart';
import '../result.dart';
import '../spec.dart';
import '../workspace.dart';
import 'commit.dart' show trailer;
import 'plan_check.dart';

/// Gets the tree ready to run [chainNumber]: plan valid, on `feat/<topic>`,
/// earlier chains reviewed, and each step's state from its commits — so a
/// halted run resumes where it stopped.
Future<GateResult> preflight(
  Workspace ws,
  String topic,
  int chainNumber,
) async {
  final plan = Plan.load(ws, topic);
  final issues = planIssues(ws, plan);
  if (issues.isNotEmpty) {
    return GateResult(
      'preflight',
      ok: false,
      summary: 'plan-check failed (${issues.length})',
      data: {'issues': issues.take(20).toList()},
    );
  }
  final chain = plan.chain(chainNumber);
  final git = Git(ws);

  final dirty = await git.dirty();
  final planOnly = dirty.every((p) => p.startsWith('${plan.dir}/'));
  if (!planOnly) {
    return GateResult(
      'preflight',
      ok: false,
      summary: 'working tree is not clean',
      data: {'dirty': dirty.take(20).toList()},
    );
  }

  final want = 'feat/$topic';
  var branch = await git.branch();
  if (branch != want) {
    if (branch != 'main' && branch != 'master') {
      return GateResult(
        'preflight',
        ok: false,
        summary: 'on "$branch" — switch to $want or main first',
      );
    }
    await git.out(['switch', if (!await git.branchExists(want)) '-c', want]);
    branch = want;
  }

  if (dirty.isNotEmpty) {
    await git.out(['add', '--all', '--', plan.dir]);
    await git.out([
      'commit',
      '-m',
      'docs($topic): plan [$topic plan]',
      '-m',
      trailer,
    ]);
  }

  for (final earlier in plan.chains.where((c) => c.number < chainNumber)) {
    if (await git.findCommit(plan.reviewTag(earlier.number)) == null) {
      return GateResult(
        'preflight',
        ok: false,
        summary:
            'chain ${earlier.tag} has not finished (no ${plan.reviewTag(earlier.number)} commit)',
      );
    }
  }
  if (await git.findCommit(plan.reviewTag(chainNumber)) != null) {
    return GateResult(
      'preflight',
      ok: false,
      summary: 'chain ${chain.tag} is already done',
    );
  }

  final steps = <Map<String, Object?>>[];
  for (final (i, s) in chain.steps.indexed) {
    final impl = await git.findCommit(plan.implTag(s.id));
    final red = await git.findCommit(plan.redTag(s.id));
    steps.add({
      'id': s.id,
      'file': s.path,
      'title': s.title,
      'tdd': s.tdd,
      'last': i == chain.steps.length - 1,
      'state': impl != null ? 'done' : (red != null ? 'red_done' : 'pending'),
    });
  }
  // The chain's diff base survives a resume: parent of its oldest commit.
  final done = await git.commitsMatching(
    r'\['
    '$topic ${chain.tag}'
    r'-[0-9]{2}( red)?\]',
  );
  final base = done.isEmpty
      ? await git.head()
      : await git.out(['rev-parse', '${done.last}^']);
  return GateResult(
    'preflight',
    ok: true,
    summary: 'chain ${chain.tag} (${chain.name}) ready on $branch',
    data: {
      'branch': branch,
      'base': base,
      'chain_dir': chain.dir,
      'steps': steps,
    },
  );
}
