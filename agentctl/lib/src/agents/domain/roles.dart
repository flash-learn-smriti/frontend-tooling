/// Every agent role the orchestrator launches: its model (fixed or the
/// ladder), tools, write access and the structured result it must return.
library;

/// One level of the escalation ladder. Every rung gets the same turn and
/// token limits (`Budgets`): a higher rung is a smarter model, not a longer
/// leash.
class Rung {
  const Rung(this.number, this.model, this.effort);

  final int number;
  final String model;
  final String effort;

  @override
  bool operator ==(Object other) =>
      other is Rung &&
      other.number == number &&
      other.model == model &&
      other.effort == effort;

  @override
  int get hashCode => Object.hash(number, model, effort);
}

/// The default ladder: Sonnet low → medium → high → Opus medium → Opus high.
/// `ladder:` in `config.yaml` replaces it (`LadderConfig`). A phase starts at
/// its role's start rung and climbs one rung after `Budgets.attemptsPerRung`
/// failed gates; failing the role's last rung halts.
const ladder = [
  Rung(1, 'sonnet', 'low'),
  Rung(2, 'sonnet', 'medium'),
  Rung(3, 'sonnet', 'high'),
  Rung(4, 'opus', 'medium'),
  Rung(5, 'opus', 'high'),
];

const _writeTools = ['Bash', 'Read', 'Edit', 'Write', 'Glob', 'Grep'];
const _readTools = ['Bash', 'Read', 'Glob', 'Grep'];

class Role {
  const Role(
    this.name, {
    required this.lessons,
    required this.schema,
    this.writes = false,
    this.model,
    this.effort,
    this.maxTurns = 60,
    this.tools = _readTools,
  });

  final String name;

  /// [lessonsPath] of `<lessons>` is injected into the role's brief.
  final String lessons;
  final bool writes;

  /// Fixed model and effort; null for ladder roles.
  final String? model;
  final String? effort;
  final int maxTurns;
  final List<String> tools;
  final Map<String, Object?> schema;

  bool get onLadder => model == null;

  /// Prompt file under `tool/agentctl/prompts/`.
  String get promptFile => 'tool/agentctl/prompts/$name.md';
}

/// What every role's prompt sits on when `budgets.system_prompt` is `replace`.
const basePromptFile = 'tool/agentctl/prompts/_base.md';

Map<String, Object?> _object(
  Map<String, Object?> properties, [
  List<String>? required,
]) => {
  'type': 'object',
  'properties': properties,
  'required': required ?? properties.keys.toList(),
  'additionalProperties': false,
};

const _str = {'type': 'string'};

Map<String, Object?> _array(Map<String, Object?> items) => {
  'type': 'array',
  'items': items,
};

Map<String, Object?> _enum(List<String> values) => {
  'type': 'string',
  'enum': values,
};

/// `test_dispute`: the gate can't pass without changing a frozen test or
/// a protected path (a wrong test, or a gate misreading correct code).
final _workResult = _object({
  'status': _enum(['done', 'test_dispute', 'blocked']),
  'summary': _str,
  'notes': _str,
});

final _implementerResult = _object(
  {
    'status': _enum(['done', 'test_dispute', 'blocked']),
    'summary': _str,
    'notes': _str,
    'dispute': _object({
      'test_file': _str,
      'case': _str,
      'claim': _str,
      'spec_quote': _str,
    }),
  },
  ['status', 'summary', 'notes'],
);

/// `remove_tests`: test names (as declared) or test file paths the fix must
/// delete or rename; the quick gate allows exactly those.
final _finding = _object(
  {
    'title': _str,
    'file': _str,
    'line': {'type': 'integer'},
    'category': _enum(['correctness', 'spec', 'convention', 'tests']),
    'package': _str,
    'body': _str,
    'spec_ref': _str,
    'remove_tests': {'type': 'array', 'items': _str},
  },
  ['title', 'file', 'line', 'category', 'package', 'body', 'spec_ref'],
);

final _reviewResult = _object({
  'findings': {'type': 'array', 'items': _finding},
});

final roles = <String, Role>{
  'test-writer': Role(
    'test-writer',
    lessons: 'test-writer',
    writes: true,
    tools: _writeTools,
    schema: _workResult,
  ),
  'implementer': Role(
    'implementer',
    lessons: 'implementer',
    writes: true,
    tools: _writeTools,
    schema: _implementerResult,
  ),
  'lint-fixer': Role(
    'lint-fixer',
    lessons: 'implementer',
    writes: true,
    tools: _writeTools,
    schema: _workResult,
  ),
  'fixer': Role(
    'fixer',
    lessons: 'implementer',
    writes: true,
    tools: _writeTools,
    schema: _workResult,
  ),
  'arbiter': Role(
    'arbiter',
    lessons: 'reviewer',
    model: 'sonnet',
    effort: 'high',
    maxTurns: 40,
    schema: _object({
      'verdict': _enum(['test_wrong', 'implementer_wrong', 'spec_wrong']),
      'authority': _str,
      'reasoning': _str,
      'instructions': _str,
    }),
  ),
  'plan-amender': Role(
    'plan-amender',
    lessons: 'planner',
    model: 'opus',
    effort: 'medium',
    maxTurns: 40,
    schema: _object({
      'status': _enum(['amended', 'cannot_amend']),
      'summary': _str,
      'edits': _array(_object({'path': _str, 'content': _str})),
    }),
  ),
  'spec-reviewer': Role(
    'spec-reviewer',
    lessons: 'reviewer',
    model: 'sonnet',
    effort: 'high',
    maxTurns: 40,
    schema: _reviewResult,
  ),
  'quality-reviewer': Role(
    'quality-reviewer',
    lessons: 'reviewer',
    model: 'sonnet',
    effort: 'high',
    maxTurns: 60,
    schema: _reviewResult,
  ),
  'skeptic': Role(
    'skeptic',
    lessons: 'reviewer',
    model: 'sonnet',
    effort: 'medium',
    maxTurns: 40,
    schema: _object({
      'verdicts': {
        'type': 'array',
        'items': _object({
          'id': _str,
          'refuted': {'type': 'boolean'},
          'reasoning': _str,
        }),
      },
    }),
  ),
  'diagnostician': Role(
    'diagnostician',
    lessons: 'implementer',
    model: 'opus',
    effort: 'high',
    maxTurns: 60,
    schema: _object({'notes': _str}),
  ),
  'scribe': Role(
    'scribe',
    lessons: '',
    model: 'haiku',
    effort: 'low',
    maxTurns: 4,
    tools: const [],
    schema: _object({'text': _str}),
  ),
  'lesson-scribe': Role(
    'lesson-scribe',
    lessons: '',
    model: 'haiku',
    effort: 'low',
    maxTurns: 4,
    tools: const [],
    schema: _object({
      'entries': {
        'type': 'array',
        'items': _object({
          'audience': _enum([
            'planner',
            'test-writer',
            'implementer',
            'reviewer',
          ]),
          'tag': _enum(lessonTagList),
          'what_went_wrong': _str,
          'rule': _str,
        }),
      },
    }),
  ),
};

Role role(String name) =>
    roles[name] ?? (throw ArgumentError('unknown role $name'));

/// What a lesson is about; a brief carries the newest few of its tags
/// (`lessonTags` in agents/domain/lessons_file.dart). An entry with no tag
/// reads as `general`.
const lessonTagList = [
  'harness',
  'assertions',
  'layout',
  'scope',
  'docs',
  'async',
  'general',
];

/// Entries a lessons file keeps; past it the wrap-up merges duplicates.
const lessonsFileCap = 24;

/// Lessons files, one per audience.
const lessonAudiences = ['planner', 'test-writer', 'implementer', 'reviewer'];

/// The vault folder holding one lessons file per audience.
const lessonsDir = 'docs/lessons/';

String lessonsPath(String audience) => '$lessonsDir$audience.md';
