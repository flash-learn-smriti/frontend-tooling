/// Every agent role the orchestrator launches: its model (fixed or the
/// ladder), tools, write access and the structured result it must return.
library;

/// One level of the escalation ladder.
class Rung {
  const Rung(this.number, this.model, this.effort, this.maxTurns);

  final int number;
  final String model;
  final String effort;
  final int maxTurns;
}

/// Sonnet low → medium → high → Opus medium → Opus high. Each phase starts at
/// rung 1 and climbs one rung per failed gate; a fifth failure halts.
const ladder = [
  Rung(1, 'sonnet', 'low', 80),
  Rung(2, 'sonnet', 'medium', 100),
  Rung(3, 'sonnet', 'high', 120),
  Rung(4, 'opus', 'medium', 150),
  Rung(5, 'opus', 'high', 150),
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

Map<String, Object?> _enum(List<String> values) => {
  'type': 'string',
  'enum': values,
};

/// `test_dispute`: the gate can't pass without changing a frozen test or
/// `tool/` (a wrong test, or a gate misreading correct code).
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

final _finding = _object({
  'title': _str,
  'file': _str,
  'line': {'type': 'integer'},
  'category': _enum(['correctness', 'spec', 'convention', 'tests']),
  'package': _str,
  'body': _str,
  'spec_ref': _str,
});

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
      'refuted': {'type': 'boolean'},
      'reasoning': _str,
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
          'what_went_wrong': _str,
          'rule': _str,
        }),
      },
    }),
  ),
};

Role role(String name) =>
    roles[name] ?? (throw ArgumentError('unknown role $name'));

/// Lessons files, one per audience.
const lessonAudiences = ['planner', 'test-writer', 'implementer', 'reviewer'];

/// The vault folder holding one lessons file per audience.
const lessonsDir = 'docs/lessons/';

String lessonsPath(String audience) => '$lessonsDir$audience.md';
