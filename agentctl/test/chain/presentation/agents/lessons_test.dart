import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/chain/presentation/agents/lessons.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

const _template =
    '- **{{date}}** · [{{tag}}] {{what}} **Rule:** {{rule}} '
    '([{{topic}} chain {{chain}}]({{pr_url}}))';

const _dispute = {
  '01': {
    '01-01': [
      {
        'dispute': {'claim': 'c'},
        'ruling': {'verdict': 'test_wrong', 'reasoning': 'r'},
      },
    ],
  },
};

Map<String, Object?> _entry(
  String audience, {
  String tag = 'general',
  String rule = 'a rule',
}) => {
  'audience': audience,
  'tag': tag,
  'what_went_wrong': 'it broke.',
  'rule': rule,
};

AgentOutcome _outcome(Map<String, Object?> structured) =>
    AgentOutcome(sessionId: 's', subtype: 'success', structured: structured);

LedgerRow _launch(String key, int rung) => LedgerRow.launch(
  key: key,
  role: 'implementer',
  rung: rung,
  attempt: 1,
  model: 'sonnet',
  effort: 'low',
  session: 's',
  launch: 'l',
);

String _entryLine(int i) => '- **2026-01-01** · [general] w$i. **Rule:** r$i.';

void main() {
  late RunUnit u;
  late MockAgentLauncher agents;
  late MockRunRecords records;
  late MockRunSupport support;
  late Lessons lessons;
  late List<String> briefs;
  late List<String> keys;
  late AgentOutcome Function(String key) answer;

  setUpAll(() => registerFallbackValue(roles['implementer']!));

  setUp(() {
    u = RunUnit();
    agents = MockAgentLauncher();
    records = MockRunRecords();
    support = MockRunSupport();
    briefs = [];
    keys = [];
    answer = (_) => _outcome(const {'entries': []});
    when(() => records.disputes()).thenReturn(const {});
    when(() => records.reviewState(any())).thenReturn(null);
    when(() => support.date()).thenReturn('2026-10-01');
    when(
      () => agents.runFixed(
        key: any(named: 'key'),
        role: any(named: 'role'),
        brief: any(named: 'brief'),
        inlined: any(named: 'inlined'),
      ),
    ).thenAnswer((i) async {
      final key = i.namedArguments[#key]! as String;
      keys.add(key);
      briefs.add(i.namedArguments[#brief]! as String);
      return answer(key);
    });
    lessons = Lessons(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      ledger: u.ledger,
      repo: Repo(
        u.ws,
        environment: const {},
        git: MockGitRepositoryInterface(),
        read: (_) => _template,
      ),
      agents: agents,
      records: records,
      support: support,
    );
  });

  test('appendLessons with no dispute, no pass above its first rung and no '
      "confirmed finding returns '' and launches no scribe (A12)", () async {
    u.ledger
      ..record(_launch('01-01/green', 3))
      ..record(const LedgerRow.pass(key: '01-01/green', rung: 3));

    expect(await lessons.appendLessons(), '');
    expect(keys, isEmpty);
  });

  test('an entry for an unknown audience is recorded as lesson_dropped naming '
      'it, and a known one is appended and returned (A12)', () async {
    when(() => records.disputes()).thenReturn(_dispute);
    answer = (_) => _outcome({
      'entries': [
        _entry('nobody', rule: 'b'),
        _entry('implementer', rule: 'd'),
      ],
    });

    final added = await lessons.appendLessons();

    expect(added, '- implementer: d');
    final dropped = u.ledger.rows().whereType<LessonDroppedRow>().single;
    expect(dropped.reason, contains('nobody'));
    expect(u.ws.read(lessonsPath('implementer')), contains('**Rule:** d'));
    expect(u.ws.exists(lessonsPath('nobody')), isFalse);
  });

  test('a lessons file over the cap is merged by wrapup/lessons-merge before '
      'any file is written (A12)', () async {
    final seeded =
        '# Lessons: planner\n'
        '${[for (var i = 0; i < lessonsFileCap; i++) _entryLine(i)].join('\n')}\n';
    u.ws.write(lessonsPath('planner'), seeded);
    when(() => records.disputes()).thenReturn(_dispute);
    final seenAtMerge = <String, Object?>{};
    answer = (key) {
      if (key == 'wrapup/lessons-merge') {
        seenAtMerge['planner'] = u.ws.read(lessonsPath('planner'));
        seenAtMerge['implementer'] = u.ws.exists(lessonsPath('implementer'));
        return _outcome({
          'text': '- **2026-01-01** · [general] merged. **Rule:** m.',
        });
      }
      return _outcome({
        'entries': [
          _entry('planner', rule: 'new planner rule'),
          _entry('implementer', rule: 'new implementer rule'),
        ],
      });
    };

    await lessons.appendLessons();

    expect(keys, ['wrapup/lessons', 'wrapup/lessons-merge']);
    expect(seenAtMerge['planner'], seeded);
    expect(seenAtMerge['implementer'], isFalse);
    final planner = u.ws.read(lessonsPath('planner'));
    expect(planner, contains('**Rule:** m.'));
    expect(planner, isNot(contains('r0.')));
    expect(
      u.ws.read(lessonsPath('implementer')),
      contains('new implementer rule'),
    );
  });

  test("a pass above the phase's first launched rung puts '<key> needed "
      "rung <n> (started at <m>): <last failure>' in the scribe's brief "
      '(A12)', () async {
    u.ledger
      ..record(_launch('01-01/green', 2))
      ..record(_launch('01-01/green', 4))
      ..record(
        const LedgerRow.pass(key: '01-01/green', rung: 4, lastFailure: 'boom'),
      );

    await lessons.appendLessons();

    expect(keys, ['wrapup/lessons']);
    expect(
      briefs.single,
      contains('01-01/green needed rung 4 (started at 2): boom'),
    );
  });

  test('a pass with no launch of its key is not a hard phase (A12)', () async {
    u.ledger.record(const LedgerRow.pass(key: '01-01/green', rung: 5));

    expect(await lessons.appendLessons(), '');
    expect(keys, isEmpty);
  });

  test('an entry with an unknown tag is written as [general] (A12)', () async {
    when(() => records.disputes()).thenReturn(_dispute);
    answer = (_) => _outcome({
      'entries': [_entry('reviewer', tag: 'not-a-tag', rule: 'r')],
    });

    await lessons.appendLessons();

    final written = u.ws.read(lessonsPath('reviewer'));
    expect(written, contains('[general] it broke.'));
    expect(written, isNot(contains('not-a-tag')));
  });

  String docOf(int n) =>
      '# Lessons: planner\n'
      '${[for (var i = 0; i < n; i++) _entryLine(i)].join('\n')}\n';

  String mergedOf(Iterable<String> lines) =>
      '# Lessons: planner\n${lines.join('\n')}\n';

  test(
    'a merge still over the cap keeps its newest cap entries (A27)',
    () async {
      answer = (_) => _outcome({
        'text': [for (var i = 10; i < 14; i++) _entryLine(i)].join('\n'),
      });

      expect(
        await lessons.capLessons(docOf(5), cap: 3),
        mergedOf([for (var i = 11; i < 14; i++) _entryLine(i)]),
      );
      expect(keys, ['wrapup/lessons-merge']);
    },
  );

  test('a merge that returns no fewer entries keeps the newest cap entries '
      'of the document (A27)', () async {
    answer = (_) => _outcome({
      'text': [for (var i = 10; i < 15; i++) _entryLine(i)].join('\n'),
    });

    expect(
      await lessons.capLessons(docOf(5), cap: 3),
      mergedOf([for (var i = 2; i < 5; i++) _entryLine(i)]),
    );
  });

  test('a merged line without a known tag is dropped (A27)', () async {
    answer = (_) => _outcome({
      'text': [
        '- **2026-01-01** · [nope] bad. **Rule:** x.',
        for (var i = 10; i < 13; i++) _entryLine(i),
      ].join('\n'),
    });

    expect(
      await lessons.capLessons(docOf(5), cap: 3),
      mergedOf([for (var i = 10; i < 13; i++) _entryLine(i)]),
    );
  });

  test('a document within the cap is kept unchanged and costs no merge '
      '(A27)', () async {
    final doc = docOf(3);

    expect(await lessons.capLessons(doc, cap: 3), doc);
    expect(keys, isEmpty);
  });
}
