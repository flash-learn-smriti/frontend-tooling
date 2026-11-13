/// The brief each agent starts from: everything it needs, assembled by the
/// orchestrator so no agent spends turns re-deriving the step's context.
library;

import 'package:agentctl/src/agents/domain/lessons_file.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
import 'package:agentctl/src/plan/domain/note_text.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_notes.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/protected_paths.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

final _frontmatter = RegExp(r'^---\r?\n.*?\r?\n---\r?\n?', dotAll: true);

/// Bodies (frontmatter stripped) of the notes [stepText] links; '' when none.
/// Depth 1: links inside a note are not followed.
///
/// Notes named in [skip] are left out: a section above already holds them.
String linkedNotesSection(
  Workspace ws,
  Plan plan,
  String stepText, {
  Set<String> skip = const {},
}) => [
  for (final name in linkedNotes(stepText, plan.topic))
    if (!skip.contains(name))
      if ('${plan.dir}/notes/$name.md' case final path when ws.exists(path))
        '### $name\n\n${ws.read(path).replaceFirst(_frontmatter, '').trim()}',
].join('\n\n');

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
/// [budgets] are the caller's.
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
  required Budgets budgets,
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
  final List<LinkedNote> specNoteList = plan.format >= 4
      ? specNotes(ws, plan)
      : const [];
  final cited = citedExamples(stepText);
  final rendered = [
    if (plan.format >= 4) ...[
      ...notesWithIds(specNoteList, step.decisions.toSet()),
      ...notesWithIds(specNoteList, cited),
    ],
  ];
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
  for (final note in rendered) {
    if (isProtectedPath(note.path, selfHosting: plan.selfHosting)) {
      whole(note.path);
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
    if (plan.format >= 4) ...[
      (
        'Decisions this step cites (notes/)',
        noteSections(notesWithIds(specNoteList, step.decisions.toSet())),
      ),
      (
        'Acceptance examples it cites (notes/)',
        noteSections(notesWithIds(specNoteList, cited)),
      ),
    ] else ...[
      (
        'Decisions this step cites (plan.md)',
        decisionRows(planDoc, step.decisions),
      ),
      (
        'Acceptance examples it cites (requirements.md)',
        acceptanceLines(requirements, cited),
      ),
    ],
    (
      'Linked notes (${plan.dir}/notes/)',
      linkedNotesSection(
        ws,
        plan,
        stepText,
        skip: {for (final note in rendered) note.name},
      ),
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
        max: budgets.lessonsMax,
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
int briefTokens(
  Workspace ws,
  Plan plan,
  Step step, {
  required Budgets budgets,
}) {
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
  required Budgets budgets,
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
