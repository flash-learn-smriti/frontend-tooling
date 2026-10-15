/// The brief each agent starts from: everything it needs, assembled by the
/// orchestrator so no agent spends turns re-deriving the step's context.
library;

import '../config.dart';
import '../core/failure_bridge.dart';
import '../protected_paths.dart';
import '../spec.dart';
import '../workspace.dart';
import '../workspace/data/repositories/config_repository.dart';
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

/// Distinct note names linked under `specs/<topic>/notes/` in [text], in order
/// of first appearance.
List<String> linkedNotes(String text, String topic) {
  final link = RegExp(
    '\\[\\[specs/${RegExp.escape(topic)}/notes/([a-z0-9_-]+)'
    r'(?:\\?[#|][^\]]*)?\]\]',
  );
  return {for (final m in link.allMatches(text)) m[1]!}.toList();
}

final _frontmatter = RegExp(r'^---\r?\n.*?\r?\n---\r?\n?', dotAll: true);

/// Bodies (frontmatter stripped) of the notes [stepText] links; '' when none.
/// Depth 1: links inside a note are not followed.
String linkedNotesSection(Workspace ws, Plan plan, String stepText) => [
  for (final name in linkedNotes(stepText, plan.topic))
    if ('${plan.dir}/notes/$name.md' case final path when ws.exists(path))
      '### $name\n\n${ws.read(path).replaceFirst(_frontmatter, '').trim()}',
].join('\n\n');

/// The requirements.md lines defining the examples in [ids], each with the
/// continuation lines up to a blank line, heading or the next list item.
String acceptanceLines(String requirements, Set<String> ids) {
  final head = RegExp(r'^\s*[-*]\s*\**(A\d+)\**');
  final item = RegExp(r'^\s*[-*]\s');
  final out = <String>[];
  final lines = requirements.split('\n');
  for (var i = 0; i < lines.length; i++) {
    final m = head.firstMatch(lines[i]);
    if (m == null || !ids.contains(m[1])) continue;
    final example = [lines[i].trimRight()];
    for (var j = i + 1; j < lines.length; j++) {
      final next = lines[j];
      if (next.trim().isEmpty || next.startsWith('#') || item.hasMatch(next)) {
        break;
      }
      example.add(next.trimRight());
    }
    out.add(example.join('\n').trim());
  }
  return out.join('\n');
}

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
      '`\$HOME` is an empty scratch mount whose writes vanish. There is no '
      'network. Editing a `pubspec.yaml` resolves dependencies for you.',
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

/// The part of markdown [text] under the heading titled [heading], up to the
/// next heading of its level or above; null when there is none.
String? markdownSection(String text, String heading) {
  final lines = text.split('\n');
  final head = RegExp(r'^(#{1,6})\s+(.*?)\s*#*\s*$');
  for (var i = 0; i < lines.length; i++) {
    final m = head.firstMatch(lines[i]);
    if (m == null || m[2] != heading) continue;
    final level = m[1]!.length;
    var end = lines.length;
    for (var j = i + 1; j < lines.length; j++) {
      final n = head.firstMatch(lines[j]);
      if (n != null && n[1]!.length <= level) {
        end = j;
        break;
      }
    }
    return lines.sublist(i, end).join('\n').trim();
  }
  return null;
}

/// The text a `read:` entry names: a whole file, or `path#Heading` for one
/// section of it. Null when the file or the heading is missing.
String? readEntry(Workspace ws, String entry) {
  final hash = entry.indexOf('#');
  final path = hash < 0 ? entry : entry.substring(0, hash);
  if (!ws.exists(path)) return null;
  final text = ws.read(path);
  if (hash < 0) return text.replaceFirst(_frontmatter, '').trim();
  return markdownSection(text, entry.substring(hash + 1));
}

/// The section of `docs/guides/testing.md` every test-writer brief inlines.
const harnessEntry = 'docs/guides/testing.md#Harness pitfalls';

/// A step's brief text, and the files that text holds whole.
typedef StepBrief = ({String text, List<String> inlined});

/// Everything about one step: its file, the Decisions and acceptance examples
/// it cites, the `read:` texts inlined, the files it changes, the lessons for
/// [role] and — for the implementer, who can't change them — its tests; for
/// the test-writer, the step's exemplar test and the harness pitfalls.
/// [budgets] defaults to the ones in `config.yaml`.
///
/// `inlined` is what `pre_read.sh` refuses to `Read` a second time: the
/// absolute path of every file the text holds in full and the role cannot
/// edit (the tool needs a `Read` before an `Edit`). So the step file, whole
/// `read:` entries and linked notes (all under `docs/`) and, for the
/// implementer, the frozen tests; never a section, nor the test-writer's own
/// files. Under self hosting a `tool/agentctl` entry is not one of them: the
/// agent edits it, so it must `Read` it itself.
StepBrief stepContext(
  Workspace ws,
  Plan plan,
  Step step,
  Role role, {
  Budgets? budgets,
}) {
  final planDoc = ws.exists('${plan.dir}/plan.md')
      ? ws.read('${plan.dir}/plan.md')
      : '';
  final requirements = ws.exists(plan.requirements)
      ? ws.read(plan.requirements)
      : '';
  final stepText = ws.read(step.path);
  final inlined = <String>[];
  void whole(String rel) {
    final path = ws.abs(rel);
    if (!inlined.contains(path)) inlined.add(path);
  }

  // Docs, tooling and the plan are read-only for every agent.
  if (isProtectedPath(step.path, selfHosting: plan.selfHosting)) {
    whole(step.path);
  }
  final notes = [
    for (final name in linkedNotes(stepText, plan.topic))
      '${plan.dir}/notes/$name.md',
  ];
  for (final note in notes) {
    if (ws.exists(note) &&
        isProtectedPath(note, selfHosting: plan.selfHosting)) {
      whole(note);
    }
  }
  for (final entry in step.read) {
    if (!entry.contains('#') &&
        isProtectedPath(entry, selfHosting: plan.selfHosting) &&
        readEntry(ws, entry) != null) {
      whole(entry);
    }
  }
  if (role.name == 'implementer') {
    for (final t in step.tests) {
      if (ws.exists(t.file)) whole(t.file);
    }
  }
  final text = sections([
    ('Step file `${step.path}`', fenced(stepText, 'markdown')),
    (
      'Decisions this step cites (plan.md)',
      decisionRows(planDoc, step.decisions),
    ),
    (
      'Acceptance examples it cites (requirements.md)',
      acceptanceLines(requirements, citedExamples(stepText)),
    ),
    (
      'Linked notes (${plan.dir}/notes/)',
      linkedNotesSection(ws, plan, stepText),
    ),
    (
      'What `read:` names (inlined; don\'t open these again)',
      [
        for (final entry in step.read)
          if (readEntry(ws, entry) case final text?)
            '### `$entry`\n\n${fenced(text, 'markdown')}',
      ].join('\n\n'),
    ),
    (
      'The files this step changes (`files:`)',
      step.files.map((f) => '- `$f`${ws.exists(f) ? '' : ' (new)'}').join('\n'),
    ),
    if (role.name == 'implementer')
      (
        'The step\'s tests (frozen; inlined)',
        [
          for (final t in step.tests)
            if (ws.exists(t.file))
              '### `${t.file}`\n\n${fenced(ws.read(t.file), 'dart')}',
        ].join('\n\n'),
      ),
    if (role.name == 'test-writer' &&
        step.exemplar.endsWith('_test.dart') &&
        ws.exists(step.exemplar))
      (
        'Exemplar test (copy its harness, not its cases)',
        '`${step.exemplar}`\n\n${fenced(ws.read(step.exemplar), 'dart')}',
      ),
    if (role.name == 'test-writer' && _hasHarness(step))
      (
        'Harness pitfalls (`docs/guides/testing.md`)',
        _withoutHeading(readEntry(ws, harnessEntry) ?? ''),
      ),
    (
      'Lessons from earlier chains',
      lessonsFor(
        ws,
        role,
        tags: lessonTags(role, tdd: step.tdd),
        max:
            (budgets ??
                    ConfigRepository(
                      ws.abs('tool/agentctl/config.yaml'),
                      files: ws.files,
                    ).budgets().orThrow())
                .lessonsMax,
      ),
    ),
  ]);
  return (text: text, inlined: inlined);
}

bool _hasHarness(Step step) => step.tdd == 'strict' || step.tdd == 'behaviour';

String _withoutHeading(String section) =>
    section.startsWith('#') ? section.split('\n').skip(1).join('\n') : section;

/// Characters a planned case adds to its test file, for tests not written yet.
const plannedCaseChars = 1200;

/// Characters of an implementer brief besides its step context: the role
/// line, the task and the ground rules.
const briefFrameChars = 3000;

/// The implementer brief of [step] in tokens (characters / 4), with
/// [plannedCaseChars] per case of a test file that doesn't exist yet: what
/// `plan-check` holds against `Budgets.briefTokens`.
int briefTokens(Workspace ws, Plan plan, Step step, {Budgets? budgets}) {
  final context = stepContext(
    ws,
    plan,
    step,
    role('implementer'),
    budgets: budgets,
  ).text.length;
  final unwritten = [
    for (final t in step.tests)
      if (!ws.exists(t.file)) t.cases.length * plannedCaseChars,
  ].fold(0, (a, b) => a + b);
  return (context + unwritten + briefFrameChars) ~/ 4;
}

/// The test-writer brief of [step] in tokens (characters / 4): what
/// `plan-check` holds against `Budgets.briefTokens` beside the implementer's.
/// It carries the exemplar and the harness section instead of the frozen tests.
int testWriterBriefTokens(
  Workspace ws,
  Plan plan,
  Step step, {
  Budgets? budgets,
}) =>
    (stepContext(
          ws,
          plan,
          step,
          role('test-writer'),
          budgets: budgets,
        ).text.length +
        briefFrameChars) ~/
    4;

/// The tags a brief for [role] carries, besides `general`, decided here and
/// not by a model. A test-writer brief for a `strict` step leaves `harness`
/// out because the harness section already covers it; a brief with no [tdd]
/// (a review pin) gets it.
Set<String> lessonTags(Role role, {String? tdd}) => switch (role.lessons) {
  'test-writer' => {
    'assertions',
    'async',
    if (tdd == null || tdd == 'behaviour') 'harness',
  },
  'implementer' => {'layout', 'scope', 'docs'},
  'reviewer' => {'assertions', 'scope', 'docs'},
  _ => const {},
};

final _lessonLine = RegExp(r'^- \*\*(\d{4}-\d{2}-\d{2})\*\* · (?:\[(\w+)\] )?');

/// The newest [max] lessons of [role]'s file whose tag is in [tags] or is
/// `general` (also an untagged line), newest first. A later line of the same
/// date counts as newer: the file is appended to.
String lessonsFor(
  Workspace ws,
  Role role, {
  required Set<String> tags,
  required int max,
}) {
  if (role.lessons.isEmpty) return '';
  final path = lessonsPath(role.lessons);
  if (!ws.exists(path)) return '';
  final entries = <(String date, int order, String line)>[];
  for (final line in ws.read(path).split('\n')) {
    if (!line.startsWith('- ')) continue;
    final m = _lessonLine.firstMatch(line);
    final tag = m?[2] ?? 'general';
    if (tag != 'general' && !tags.contains(tag)) continue;
    entries.add((m?[1] ?? '', entries.length, line));
  }
  entries.sort((a, b) {
    final byDate = b.$1.compareTo(a.$1);
    return byDate != 0 ? byDate : b.$2.compareTo(a.$2);
  });
  return [for (final e in entries.take(max)) e.$3].join('\n');
}
