library;

import 'package:agentctl/src/agents/domain/lessons_file.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/agents/domain/shared_support.dart';
import 'package:agentctl/src/agents/domain/step_brief_existing_tests.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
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
  final _BriefContext c = _BriefContext(
    ws: ws,
    plan: plan,
    step: step,
    role: role,
    budgets: budgets,
    harness: harnessEntry,
    planDoc: _readIfExists(ws, '${plan.dir}/plan.md'),
    requirements: _readIfExists(ws, plan.requirements),
    stepText: ws.read(step.path),
    specNoteList: plan.format >= 4 ? specNotes(ws, plan) : const <LinkedNote>[],
  );
  final List<String> inlined = _inlinedFiles(c);
  final String text = sections(_sections(c));
  return (text: text, inlined: inlined);
}

String _readIfExists(Workspace ws, String path) =>
    ws.exists(path) ? ws.read(path) : '';

class _BriefContext {
  _BriefContext({
    required this.ws,
    required this.plan,
    required this.step,
    required this.role,
    required this.budgets,
    required this.harness,
    required this.planDoc,
    required this.requirements,
    required this.stepText,
    required this.specNoteList,
  }) : cited = citedExamples(stepText);

  final Workspace ws;
  final Plan plan;
  final Step step;
  final Role role;
  final Budgets budgets;
  final String? harness;
  final String planDoc;
  final String requirements;
  final String stepText;
  final List<LinkedNote> specNoteList;
  final Set<String> cited;

  bool get isTestWriter => role.name == 'test-writer';

  bool get isImplementer => role.name == 'implementer';

  List<LinkedNote> get rendered => plan.format >= 4
      ? <LinkedNote>[
          ...notesWithIds(specNoteList, step.decisions.toSet()),
          ...notesWithIds(specNoteList, cited),
        ]
      : const <LinkedNote>[];

  bool isProtected(String path) =>
      isProtectedPath(path, selfHosting: plan.selfHosting);
}

List<String> _inlinedFiles(_BriefContext c) {
  final List<String> inlined = <String>[];
  for (final String rel in _wholeFileCandidates(c)) {
    final String path = c.ws.abs(rel);
    if (!inlined.contains(path)) {
      inlined.add(path);
    }
  }
  return inlined;
}

List<String> _wholeFileCandidates(_BriefContext c) => <String>[
  if (c.isProtected(c.step.path)) c.step.path,
  ..._protectedLinkedNotePaths(c),
  for (final LinkedNote note in c.rendered)
    if (c.isProtected(note.path)) note.path,
  ..._protectedReadEntries(c),
  ..._implementerTestFiles(c),
];

List<String> _protectedLinkedNotePaths(_BriefContext c) => <String>[
  for (final String name in linkedNotes(c.stepText, c.plan.topic))
    if (_isProtectedNote(c, '${c.plan.dir}/notes/$name.md'))
      '${c.plan.dir}/notes/$name.md',
];

bool _isProtectedNote(_BriefContext c, String path) =>
    c.ws.exists(path) && c.isProtected(path);

List<String> _protectedReadEntries(_BriefContext c) => <String>[
  for (final String entry in c.step.read)
    if (_isProtectedReadEntry(c, entry)) entry,
];

bool _isProtectedReadEntry(_BriefContext c, String entry) =>
    !entry.contains('#') &&
    c.isProtected(entry) &&
    readEntry(c.ws, entry) != null;

List<String> _implementerTestFiles(_BriefContext c) => <String>[
  if (c.isImplementer)
    for (final TestSpec t in c.step.tests)
      if (c.ws.exists(t.file)) t.file,
];

List<(String, String)> _sections(_BriefContext c) => <(String, String)>[
  ('Step file `${c.step.path}`', fenced(c.stepText, 'markdown')),
  ..._citedSections(c),
  (
    'Linked notes (${c.plan.dir}/notes/)',
    linkedNotesSection(
      c.ws,
      c.plan,
      c.stepText,
      skip: <String>{for (final LinkedNote note in c.rendered) note.name},
    ),
  ),
  ..._affectedTestSections(c),
  (
    "What `read:` names (inlined; don't open these again)",
    _readEntriesSection(c),
  ),
  ('The files this step changes (`files:`)', _filesSection(c)),
  ..._frozenTestSections(c),
  ..._testWriterExtras(c),
  (
    'Lessons from earlier chains',
    lessonsFor(
      c.ws,
      c.role,
      tags: lessonTags(c.role, tdd: c.step.tdd),
      max: c.budgets.lessonsMax,
    ),
  ),
];

List<(String, String)> _citedSections(_BriefContext c) {
  if (c.plan.format >= 4) {
    return <(String, String)>[
      (
        'Decisions this step cites (notes/)',
        noteSections(notesWithIds(c.specNoteList, c.step.decisions.toSet())),
      ),
      (
        'Acceptance examples it cites (notes/)',
        noteSections(notesWithIds(c.specNoteList, c.cited)),
      ),
    ];
  }
  return <(String, String)>[
    (
      'Decisions this step cites (plan.md)',
      decisionRows(c.planDoc, c.step.decisions),
    ),
    (
      'Acceptance examples it cites (requirements.md)',
      acceptanceLines(c.requirements, c.cited),
    ),
  ];
}

List<(String, String)> _affectedTestSections(_BriefContext c) {
  if (!c.isTestWriter) {
    return const <(String, String)>[];
  }
  return <(String, String)>[
    ('Existing tests this step affects', existingTestsSection(c.ws, c.step)),
    ('Import these, never redeclare', sharedSupportSection(c.ws, c.step)),
  ];
}

String _readEntriesSection(_BriefContext c) => <String>[
  for (final String entry in c.step.read)
    if (readEntry(c.ws, entry) case final String text?)
      '### `$entry`\n\n${fenced(text, 'markdown')}',
].join('\n\n');

String _filesSection(_BriefContext c) => c.step.files
    .map((String f) => '- `$f`${c.ws.exists(f) ? '' : ' (new)'}')
    .join('\n');

List<(String, String)> _frozenTestSections(_BriefContext c) {
  if (!c.isImplementer) {
    return const <(String, String)>[];
  }
  return <(String, String)>[
    (
      "The step's tests (frozen; inlined)",
      <String>[
        for (final TestSpec t in c.step.tests)
          if (c.ws.exists(t.file))
            '### `${t.file}`\n\n${fenced(c.ws.read(t.file), 'dart')}',
      ].join('\n\n'),
    ),
  ];
}

List<(String, String)> _testWriterExtras(_BriefContext c) => <(String, String)>[
  ..._exemplarSection(c),
  ..._harnessSection(c),
];

List<(String, String)> _exemplarSection(_BriefContext c) {
  final String exemplar = c.step.exemplar;
  if (!c.isTestWriter ||
      !exemplar.endsWith('_test.dart') ||
      !c.ws.exists(exemplar)) {
    return const <(String, String)>[];
  }
  return <(String, String)>[
    (
      'Exemplar test (copy its harness, not its cases)',
      '`$exemplar`\n\n${fenced(c.ws.read(exemplar), 'dart')}',
    ),
  ];
}

List<(String, String)> _harnessSection(_BriefContext c) {
  final String? harness = c.harness;
  if (!c.isTestWriter || !_hasHarness(c.step) || harness == null) {
    return const <(String, String)>[];
  }
  return <(String, String)>[
    (
      'Harness pitfalls (`${HostProfile.current.testingGuide}`)',
      _withoutHeading(readEntry(c.ws, harness) ?? ''),
    ),
  ];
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
