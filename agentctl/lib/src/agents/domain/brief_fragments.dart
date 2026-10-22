import '../../orchestrator/gate_runner.dart';
import '../../plan/domain/spec_text.dart';

/// What the sandbox and hooks do, so an agent doesn't waste turns on them.
String groundRules({
  required String worktree,
  required bool writes,
  String? selfCheck,
}) => [
  '- You work in the worktree `$worktree`. Nothing outside it is reachable; '
      '`\$HOME` is an empty scratch mount whose writes vanish. There is no '
      'network. Dependencies and versions are the plan\'s: the workflow '
      'applied the step\'s `deps:` and `version:` before you started, and no '
      '`pubspec.yaml`, `pubspec_overrides.yaml` or `pubspec.lock` is yours to '
      'edit. If the work needs a dependency the step doesn\'t declare, end '
      'with `test_dispute` naming it. A **Do** bullet that bumps a version or '
      'edits a pubspec is the workflow\'s: skip it.',
  '- Git is read-only for you and there is no `gh`: the workflow commits your '
      'work after its gate passes.',
  '- `git status` may list `.bashrc`, `.bash_profile`, `.claude/commands` and '
      'similar: sandbox placeholders, not real files. Ignore them.',
  if (writes)
    '- Never run `just test`, `just lint` or the `chain-gate` gate '
        'yourself: they take minutes and most of the machine\'s memory, and the '
        'workflow runs them. Check your work with `dart run '
        'tool/agentctl/bin/agentctl.dart t <test files>`: it prints only the '
        'failures. Raw `flutter test` and codegen are blocked; generate with '
        '`dart run tool/agentctl/bin/gen.dart <package>`.',
  if (writes) ...[
    '- `docs/`, `tool/`, `.claude/`, `justfile` and every '
        '`analysis_options.yaml` are read-only.',
    '- Each `.dart` file you edit is analyzed automatically; errors and '
        'warnings come back after the edit. Don\'t format or fix lints by '
        'hand: the polish phase runs `dart format` and `dart fix`.',
    '- Your run has a hard token limit, and every turn re-sends the whole '
        'conversation: what you need is in this brief, so don\'t re-read it '
        'from disk, and keep command output short (`| tail -30`).',
  ],
  if (selfCheck != null)
    '- This phase passes when `dart run tool/agentctl/bin/agentctl.dart '
        '$selfCheck` does: run it yourself before you finish. It prints one JSON '
        'verdict naming what fails; to see why, run just that test file. '
        'Don\'t open its report under `.agent/runs/`: it is long. When you finish, the workflow runs it; if it fails, '
        'a fresh attempt gets the result and your work so far. If it '
        'cannot pass without changing a frozen test or `tool/` (the test is '
        'wrong, or the gate misreads correct code), return status '
        '`test_dispute` with the evidence in `notes` instead of working around '
        'it; if you cannot proceed, return `blocked`.',
].join('\n');

/// [diff] cut to whole per-file diffs of at most [cap] characters, and the
/// files it left out, so an agent reads only those. A first file over [cap]
/// is kept as far as [cap] reaches and counts as cut.
({String text, List<String> cut}) capDiff(String diff, int cap) {
  if (diff.length <= cap) return (text: diff, cut: const []);
  final header = RegExp(r'^diff --git a/(.+?) b/');
  final kept = StringBuffer();
  final cut = <String>[];
  for (final part in diff.split(RegExp(r'(?=^diff --git )', multiLine: true))) {
    if (cut.isEmpty && kept.length + part.length <= cap) {
      kept.write(part);
      continue;
    }
    if (cut.isEmpty && kept.isEmpty) kept.write(part.substring(0, cap));
    cut.add(header.firstMatch(part)?[1] ?? '(unnamed)');
  }
  return (text: kept.toString(), cut: cut);
}

/// What earlier attempts at the phase got wrong: the last failure with its
/// evidence, earlier ones as their summary. The next attempt is a fresh
/// session, so this is all it knows of them.
String failuresSection(List<GateOutcome> failures) {
  if (failures.isEmpty) return '';
  final last = failures.last;
  return [
    'Earlier attempts at this phase failed their gate; their changes are still '
        'in the worktree (see **Work so far**). Fix what the gate reports — '
        'build on that work, don\'t start over or layer on top.',
    if (failures.length > 1)
      [
        for (final (i, f) in failures.indexed.take(failures.length - 1))
          '- Failure ${i + 1}: ${f.summary}',
      ].join('\n'),
    if (failures.length > 1 &&
        failures[failures.length - 2].fingerprint == last.fingerprint)
      'The previous attempt changed nothing the gate can see: the result below '
          'is identical to the one before it. If the gate cannot pass without '
          'changing a frozen test or `tool/`, return `test_dispute` with the '
          'evidence.',
    '### Failure ${failures.length} (the latest)',
    fenced(last.feedback, 'json'),
    if (last.evidence.isNotEmpty) fenced(last.evidence),
  ].join('\n\n');
}
