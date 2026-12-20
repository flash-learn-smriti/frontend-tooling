library;

import 'package:agentctl/src/agents/domain/lessons_file.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/agents/domain/shared_support.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/plan/domain/breaking_symbols.dart';
import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
import 'package:agentctl/src/plan/domain/existing_tests.dart';
import 'package:agentctl/src/plan/domain/note_text.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_notes.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/protected_paths.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

final RegExp _frontmatter = RegExp(r'^---\r?\n.*?\r?\n---\r?\n?', dotAll: true);

/// ponytail: Follows only the links in the step text at depth 1; links inside a
/// linked note are not followed.
String linkedNotesSection(
  Workspace ws,
  Plan plan,
  String stepText, {
  Set<String> skip = const <String>{},
}) => <String>[
  for (final String name in linkedNotes(stepText, plan.topic))
    if (!skip.contains(name))
      if ('${plan.dir}/notes/$name.md' case final String path
          when ws.exists(path))
        '### $name\n\n${ws.read(path).replaceFirst(_frontmatter, '').trim()}',
].join('\n\n');

String? readEntry(Workspace ws, String entry) {
  final int hash = entry.indexOf('#');
  final String path = hash < 0 ? entry : entry.substring(0, hash);
  if (!ws.exists(path)) {
    return null;
  }
  final String text = ws.read(path);
  if (hash < 0) {
    return text.replaceFirst(_frontmatter, '').trim();
  }
  return markdownSection(text, entry.substring(hash + 1));
}

String? get harnessEntry {
  final String? guide = HostProfile.current.testingGuide;
  return guide == null ? null : '$guide#Harness pitfalls';
}

typedef StepBrief = ({String text, List<String> inlined});

StepBrief stepContext(
  Workspace ws,
  Plan plan,
  Step step,
  Role role, {
  required Budgets budgets,
}) {
  final String? harness = harnessEntry;
  final String planDoc = ws.exists('${plan.dir}/plan.md')
      ? ws.read('${plan.dir}/plan.md')
      : '';
  final String requirements = ws.exists(plan.requirements)
      ? ws.read(plan.requirements)
      : '';
  final String stepText = ws.read(step.path);
  final List<String> inlined = <String>[];
  void whole(String rel) {
    final String path = ws.abs(rel);
    if (!inlined.contains(path)) {
      inlined.add(path);
    }
  }

  if (isProtectedPath(step.path, selfHosting: plan.selfHosting)) {
    whole(step.path);
  }
  final List<LinkedNote> specNoteList = plan.format >= 4
      ? specNotes(ws, plan)
      : const <LinkedNote>[];
  final Set<String> cited = citedExamples(stepText);
  final List<LinkedNote> rendered = <LinkedNote>[
    if (plan.format >= 4) ...<LinkedNote>[
      ...notesWithIds(specNoteList, step.decisions.toSet()),
      ...notesWithIds(specNoteList, cited),
    ],
  ];
  final List<String> notes = <String>[
    for (final String name in linkedNotes(stepText, plan.topic))
      '${plan.dir}/notes/$name.md',
  ];
  for (final String note in notes) {
    if (ws.exists(note) &&
        isProtectedPath(note, selfHosting: plan.selfHosting)) {
      whole(note);
    }
  }
  for (final LinkedNote note in rendered) {
    if (isProtectedPath(note.path, selfHosting: plan.selfHosting)) {
      whole(note.path);
    }
  }
  for (final String entry in step.read) {
    if (!entry.contains('#') &&
        isProtectedPath(entry, selfHosting: plan.selfHosting) &&
        readEntry(ws, entry) != null) {
      whole(entry);
    }
  }
  if (role.name == 'implementer') {
    for (final TestSpec t in step.tests) {
      if (ws.exists(t.file)) {
        whole(t.file);
      }
    }
  }
  final String text = sections(<(String, String)>[
    ('Step file `${step.path}`', fenced(stepText, 'markdown')),
    if (plan.format >= 4) ...<(String, String)>[
      (
        'Decisions this step cites (notes/)',
        noteSections(notesWithIds(specNoteList, step.decisions.toSet())),
      ),
      (
        'Acceptance examples it cites (notes/)',
        noteSections(notesWithIds(specNoteList, cited)),
      ),
    ] else ...<(String, String)>[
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
        skip: <String>{for (final LinkedNote note in rendered) note.name},
      ),
    ),
    if (role.name == 'test-writer')
      ('Existing tests this step affects', existingTestsSection(ws, step)),
    if (role.name == 'test-writer')
      ('Import these, never redeclare', sharedSupportSection(ws, step)),
    (
      "What `read:` names (inlined; don't open these again)",
      <String>[
        for (final String entry in step.read)
          if (readEntry(ws, entry) case final String text?)
            '### `$entry`\n\n${fenced(text, 'markdown')}',
      ].join('\n\n'),
    ),
    (
      'The files this step changes (`files:`)',
      step.files
          .map((String f) => '- `$f`${ws.exists(f) ? '' : ' (new)'}')
          .join('\n'),
    ),
    if (role.name == 'implementer')
      (
        "The step's tests (frozen; inlined)",
        <String>[
          for (final TestSpec t in step.tests)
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
    if (role.name == 'test-writer' && _hasHarness(step) && harness != null)
      (
        'Harness pitfalls (`${HostProfile.current.testingGuide}`)',
        _withoutHeading(readEntry(ws, harness) ?? ''),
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

final RegExp _growBullet = RegExp(
  r'^- (?:Add|Register|Append|Insert|Push)\b.*?\b(?:to|in|into) `(\w+)`',
);

final RegExp _sizePin = RegExp(r'hasLength\(\d+\)');

String existingTestsSection(Workspace ws, Step step) {
  final List<String> symbols = <String>[
    for (final BreakingSymbol s in breakingSymbols(step)) s.name,
  ];
  final List<String> dirs = stepTestScopeDirs(ws, step.packages);
  final List<ExistingTestHit> hits = existingTestHits(ws, dirs, symbols);
  final Set<String> grown = <String>{
    for (final String line in (markdownSection(step.body, 'Do') ?? '').split(
      '\n',
    ))
      if (_growBullet.firstMatch(line) case final RegExpMatch m?) m[1]!,
  };
  final List<String> pins = <String>[
    for (final String file in testFilesIn(ws, dirs))
      for (final (int, String) line in ws.read(file).split('\n').indexed)
        if (_sizePin.stringMatch(line.$2) case final String pin?)
          if (_grownBy(line.$2, grown) case final String collection?)
            '- `$file:${line.$1 + 1}` — `$pin` on `$collection`',
  ];
  const String scope =
      'Test code that names a symbol this step deletes, renames or re-signs '
      '(from the Do list and `stubs:`), searched in `test/`, `integration_test/` '
      "and `test/harness/` of the step's packages and of the packages that depend on them. "
      'Each file below is edited to match the step, or its reason for staying as it is goes in `notes`.';
  const String pinScope =
      'Size pins on a collection the Do list grows (`hasLength(<n>)` in the files above): '
      'update the count or explain it in `notes`.';
  return <String>[
    scope,
    if (hits.isEmpty)
      '- none found.'
    else
      for (final ExistingTestHit h in hits)
        '- `${h.file}:${h.line}` — `${h.symbol}`',
    if (grown.isNotEmpty) ...<String>[
      pinScope,
      if (pins.isEmpty) '- none found.' else pins.join('\n'),
    ],
  ].join('\n\n');
}

String? _grownBy(String line, Set<String> grown) {
  for (final String name in grown) {
    if (RegExp(r'\b' + RegExp.escape(name) + r'\b').hasMatch(line)) {
      return name;
    }
  }
  return null;
}

bool _hasHarness(Step step) => step.tdd == 'strict' || step.tdd == 'behaviour';

String _withoutHeading(String section) =>
    section.startsWith('#') ? section.split('\n').skip(1).join('\n') : section;

const int plannedCaseChars = 1200;

const int briefFrameChars = 3000;

int briefTokens(
  Workspace ws,
  Plan plan,
  Step step, {
  required Budgets budgets,
}) {
  final int context = stepContext(
    ws,
    plan,
    step,
    role('implementer'),
    budgets: budgets,
  ).text.length;
  final int unwritten = <int>[
    for (final TestSpec t in step.tests)
      if (!ws.exists(t.file)) t.cases.length * plannedCaseChars,
  ].fold(0, (int a, int b) => a + b);
  return (context + unwritten + briefFrameChars) ~/ 4;
}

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
