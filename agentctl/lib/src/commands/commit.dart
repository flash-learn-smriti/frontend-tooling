import '../git.dart';
import '../result.dart';
import '../spec.dart';
import '../workspace.dart';

const trailer = 'Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>';

/// Files a phase may commit besides its packages' own.
bool _alwaysAllowed(String path, String topic) =>
    path == 'pubspec.lock' ||
    path.startsWith('${Plan.dirOf(topic)}/requirements.md');

/// Commits exactly what a phase changed, inside the step's (or chain's)
/// packages. `red-fix` — a test corrected after a dispute — commits only test
/// files and leaves the implementer's work in the tree.
Future<GateResult> commitPhase(
  Workspace ws,
  String topic,
  String target,
  String phase,
) async {
  final plan = Plan.load(ws, topic);
  final git = Git(ws);

  final List<String> packageNames;
  final String subject;
  switch (phase) {
    case 'red' || 'red-fix' || 'impl':
      final step = plan.step(target);
      packageNames = step.packages;
      subject = phase != 'impl'
          ? 'test${step.scope == null ? '' : '(${step.scope})'}: '
                'pin ${_lower(step.title)} ${plan.redTag(step.id)}'
          : '${step.commit} ${plan.implTag(step.id)}';
    case 'review':
      final chain = plan.chain(int.parse(target));
      packageNames = {for (final s in chain.steps) ...s.packages}.toList();
      subject =
          'fix($topic): chain ${chain.tag} review ${plan.reviewTag(chain.number)}';
    default:
      throw GateError('phase must be red, red-fix, impl or review');
  }

  final dirs = [
    for (final n in packageNames)
      ws.packageDir(n) ?? (throw GateError('unknown package $n')),
  ];
  final all = await git.uncommitted();
  final changes = phase == 'red-fix'
      ? all.where((c) => c.isTest).toList()
      : all;
  final outside = [
    for (final c in changes)
      if (!_alwaysAllowed(c.path, topic) &&
          !dirs.any((d) => c.path.startsWith('$d/')))
        c.path,
  ];
  if (outside.isNotEmpty) {
    return GateResult(
      'commit',
      ok: false,
      summary:
          'changes outside ${packageNames.join(', ')}: ${outside.join(', ')}',
      data: {'outside': outside},
    );
  }
  if (phase == 'red' || phase == 'red-fix') {
    final deleted = [
      for (final c in changes)
        if (c.status == 'D') c.path,
    ];
    if (deleted.isNotEmpty) {
      return GateResult(
        'commit',
        ok: false,
        summary: 'red may not delete files: ${deleted.join(', ')}',
      );
    }
  }
  if (changes.isEmpty && phase == 'red-fix') {
    return GateResult(
      'commit',
      ok: true,
      summary: 'no test changes — nothing to commit',
      data: {'committed': false},
    );
  }
  if (changes.isEmpty && phase != 'review') {
    return GateResult(
      'commit',
      ok: false,
      summary: 'nothing to commit for $phase',
    );
  }

  if (changes.isNotEmpty) {
    await git.out([
      'add',
      '--all',
      '--',
      ...{for (final c in changes) c.path},
    ]);
  }
  await git.out([
    'commit',
    if (changes.isEmpty) '--allow-empty',
    '-m',
    subject,
    '-m',
    trailer,
  ]);
  final sha = await git.head();
  return GateResult(
    'commit',
    ok: true,
    summary: '${sha.substring(0, 8)} $subject',
    data: {'sha': sha, 'subject': subject, 'files': changes.length},
  );
}

String _lower(String s) => s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);
