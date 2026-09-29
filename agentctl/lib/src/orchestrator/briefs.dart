/// The brief each agent starts from: everything it needs, assembled by the
/// orchestrator so no agent spends turns re-deriving the step's context.
library;

import '../spec.dart';
import '../workspace.dart';
import 'gate_runner.dart';
import 'roles.dart';

/// Rows of plan.md's Decisions table whose id is in [ids], with its header.
String decisionRows(String planDoc, Iterable<String> ids) {
  final wanted = ids.toSet();
  if (wanted.isEmpty) return '';
  final rows = [
    for (final line in planDoc.split('\n'))
      if (RegExp(r'^\|\s*\**(D\d+)\**\s*\|').firstMatch(line) case final m?
          when wanted.contains(m[1]))
        line,
  ];
  if (rows.isEmpty) return '';
  return [
    '| # | Topic | Decision |',
    '| --- | --- | --- |',
    ...rows,
  ].join('\n');
}

/// Acceptance-example ids (`A3`) cited anywhere in [text].
Set<String> citedExamples(String text) => {
  for (final m in RegExp(r'\bA(\d+)\b').allMatches(text)) 'A${m[1]}',
};

/// The requirements.md lines defining the examples in [ids].
String acceptanceLines(String requirements, Set<String> ids) => [
  for (final line in requirements.split('\n'))
    if (RegExp(r'^\s*[-*]\s*\**(A\d+)\**').firstMatch(line) case final m?
        when ids.contains(m[1]))
      line.trim(),
].join('\n');

/// Markdown sections, dropping empty ones.
String sections(List<(String, String)> parts) => [
  for (final (title, body) in parts)
    if (body.trim().isNotEmpty)
      title.isEmpty ? body.trim() : '## $title\n\n${body.trim()}',
].join('\n\n');

String fenced(String text, [String lang = '']) =>
    '```$lang\n${text.trim()}\n```';

/// What the sandbox and hooks do, so an agent doesn't waste turns on them.
String groundRules({
  required String worktree,
  required bool writes,
  String? selfCheck,
}) => [
  '- You work in the worktree `$worktree`. Nothing outside it is reachable; '
      '`\$HOME` is an empty scratch mount whose writes vanish. Network reaches '
      'pub.dev only.',
  '- Git is read-only for you and there is no `gh`: the workflow commits your '
      'work after its gate passes.',
  '- `git status` may list `.bashrc`, `.bash_profile`, `.claude/commands` and '
      'similar: sandbox placeholders, not real files. Ignore them.',
  if (writes)
    '- Never run `just test`, `just lint` or the `goal` / `chain-gate` gates '
        'yourself: they take minutes and most of the machine\'s memory, and the '
        'workflow runs them. Check your work with the affected packages\' tests '
        '(`cd packages/<name> && flutter test --no-pub <files>`).',
  if (writes) ...[
    '- `docs/`, `tool/`, `.claude/`, `justfile` and every '
        '`analysis_options.yaml` are read-only.',
    '- Each `.dart` file you edit is formatted, `dart fix`ed and analyzed '
        'automatically; diagnostics come back after the edit. The file may '
        'change under you, so re-read before the next edit.',
  ],
  if (selfCheck != null)
    '- This phase passes when `dart run tool/agentctl/bin/agentctl.dart '
        '$selfCheck` does: run it yourself before you finish (one JSON verdict; '
        'the full report lands under `.agent/runs/`). When you finish, the '
        'workflow runs it; if it fails you are resumed with the result. If a '
        'test itself is wrong, return status `test_dispute` instead of working '
        'around it; if you cannot proceed, return `blocked`.',
].join('\n');

String failuresSection(List<GateOutcome> failures, int rung) {
  if (failures.isEmpty) return '';
  // Rung 2 sees the last failure; rungs 3+ see every earlier one.
  final shown = rung <= 2 ? [failures.last] : failures;
  return [
    'Earlier attempts at this phase failed their gate. Fix what the gate '
        'reports — start from `git diff`, don\'t layer on top.',
    for (final (i, f) in shown.indexed) ...[
      '### Failure ${failures.length - shown.length + i + 1}',
      fenced(f.feedback, 'json'),
    ],
  ].join('\n\n');
}

/// Everything about one step: its file, the Decisions and acceptance examples
/// it cites, and the lessons for [role].
String stepContext(Workspace ws, Plan plan, Step step, Role role) {
  final planDoc = ws.exists('${plan.dir}/plan.md')
      ? ws.read('${plan.dir}/plan.md')
      : '';
  final requirements = ws.exists(plan.requirements)
      ? ws.read(plan.requirements)
      : '';
  final stepText = ws.read(step.path);
  return sections([
    ('Step file `${step.path}`', fenced(stepText, 'markdown')),
    (
      'Decisions this step cites (plan.md)',
      decisionRows(planDoc, step.decisions),
    ),
    (
      'Acceptance examples it cites (requirements.md)',
      acceptanceLines(requirements, citedExamples(stepText)),
    ),
    ('Lessons from earlier chains', lessonsFor(ws, role)),
  ]);
}

String lessonsFor(Workspace ws, Role role) {
  if (role.lessons.isEmpty) return '';
  final path = lessonsPath(role.lessons);
  if (!ws.exists(path)) return '';
  final entries = [
    for (final line in ws.read(path).split('\n'))
      if (line.startsWith('- ')) line,
  ];
  return entries.join('\n');
}
