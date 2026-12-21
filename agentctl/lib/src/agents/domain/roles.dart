library;

import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:meta/meta.dart';

@immutable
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

const List<Rung> ladder = <Rung>[
  Rung(1, 'sonnet', 'low'),
  Rung(2, 'sonnet', 'medium'),
  Rung(3, 'sonnet', 'high'),
  Rung(4, 'opus', 'medium'),
  Rung(5, 'opus', 'high'),
];

const List<String> _writeTools = <String>[
  'Bash',
  'Read',
  'Edit',
  'Write',
  'Glob',
  'Grep',
];
const List<String> _readTools = <String>['Bash', 'Read', 'Glob', 'Grep'];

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

  final String lessons;
  final bool writes;

  final String? model;
  final String? effort;
  final int maxTurns;
  final List<String> tools;
  final Map<String, Object?> schema;

  bool get onLadder => model == null;

  String get promptFile => HostProfile.current.agentctlPath('prompts/$name.md');
}

String get basePromptFile =>
    HostProfile.current.agentctlPath('prompts/_base.md');

Map<String, Object?> _object(
  Map<String, Object?> properties, [
  List<String>? required,
]) => <String, Object?>{
  'type': 'object',
  'properties': properties,
  'required': required ?? properties.keys.toList(),
  'additionalProperties': false,
};

const Map<String, String> _str = <String, String>{'type': 'string'};

Map<String, Object?> _array(Map<String, Object?> items) => <String, Object?>{
  'type': 'array',
  'items': items,
};

Map<String, Object?> _enum(List<String> values) => <String, Object?>{
  'type': 'string',
  'enum': values,
};

final Map<String, Object?> _workResult = _object(<String, Object?>{
  'status': _enum(<String>['done', 'test_dispute', 'blocked']),
  'summary': _str,
  'notes': _str,
});

final Map<String, Object?> _implementerResult = _object(
  <String, Object?>{
    'status': _enum(<String>['done', 'test_dispute', 'blocked']),
    'summary': _str,
    'notes': _str,
    'dispute': _object(<String, Object?>{
      'test_file': _str,
      'case': _str,
      'claim': _str,
      'spec_quote': _str,
    }),
  },
  <String>['status', 'summary', 'notes'],
);

final Map<String, Object?> _finding = _object(
  <String, Object?>{
    'title': _str,
    'file': _str,
    'line': <String, String>{'type': 'integer'},
    'category': _enum(<String>['correctness', 'spec', 'convention', 'tests']),
    'package': _str,
    'body': _str,
    'spec_ref': _str,
    'rule': <String, Object>{
      'type': 'string',
      'pattern': r'^(judgment|smriti/[a-z0-9-]+)$',
    },
    'remove_tests': <String, Object>{'type': 'array', 'items': _str},
  },
  <String>[
    'title',
    'file',
    'line',
    'category',
    'package',
    'body',
    'spec_ref',
    'rule',
  ],
);

final Map<String, Object?> _reviewResult = _object(<String, Object?>{
  'findings': <String, Object>{'type': 'array', 'items': _finding},
});

final Map<String, Role> roles = <String, Role>{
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
  'prober': Role(
    'prober',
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
    schema: _object(<String, Object?>{
      'verdict': _enum(<String>[
        'test_wrong',
        'implementer_wrong',
        'spec_wrong',
        'defer',
      ]),
      'rule': _str,
      'file': _str,
      'reason': _str,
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
    schema: _object(<String, Object?>{
      'status': _enum(<String>['amended', 'cannot_amend']),
      'summary': _str,
      'edits': _array(
        _object(<String, Object?>{'path': _str, 'content': _str}),
      ),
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
    schema: _reviewResult,
  ),
  'skeptic': Role(
    'skeptic',
    lessons: 'reviewer',
    model: 'sonnet',
    effort: 'medium',
    maxTurns: 40,
    schema: _object(<String, Object?>{
      'verdicts': <String, Object>{
        'type': 'array',
        'items': _object(<String, Object?>{
          'id': _str,
          'refuted': <String, String>{'type': 'boolean'},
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
    schema: _object(<String, Object?>{'notes': _str}),
  ),
  'scribe': Role(
    'scribe',
    lessons: '',
    model: 'haiku',
    effort: 'low',
    maxTurns: 4,
    tools: const <String>[],
    schema: _object(<String, Object?>{'text': _str}),
  ),
  'lesson-scribe': Role(
    'lesson-scribe',
    lessons: '',
    model: 'haiku',
    effort: 'low',
    maxTurns: 4,
    tools: const <String>[],
    schema: _object(<String, Object?>{
      'entries': <String, Object>{
        'type': 'array',
        'items': _object(<String, Object?>{
          'audience': _enum(<String>[
            'planner',
            'test-writer',
            'implementer',
            'reviewer',
          ]),
          'tag': _enum(lessonTagList),
          'what_went_wrong': _str,
          'rule': _str,
          'checkable': _enum(<String>['yes', 'no']),
        }),
      },
    }),
  ),
};

Role role(String name) =>
    roles[name] ?? (throw ArgumentError('unknown role $name'));

const List<String> lessonTagList = <String>[
  'harness',
  'assertions',
  'layout',
  'scope',
  'docs',
  'async',
  'general',
];

const int lessonsFileCap = 24;

const int lessonsWordCap = 1000;

const List<String> lessonAudiences = <String>[
  'planner',
  'test-writer',
  'implementer',
  'reviewer',
];

const Map<String, List<String>> retiredLessonPhrases = <String, List<String>>{
  'planner': <String>['removes.tests', 'removes:` `tests'],
};

String get lessonsDir => '${HostProfile.current.lessonsDir}/';

String lessonsPath(String audience) => '$lessonsDir$audience.md';
