import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/chain/domain/entities/review_state.dart';
import 'package:agentctl/src/chain/presentation/agents/lessons.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

const String _kTemplate =
    '- **{{date}}** · [{{tag}}] [checkable: {{checkable}}] {{what}} '
    '**Rule:** {{rule}} '
    '([{{topic}} chain {{chain}}]({{pr_url}}))';

const Map<String, Map<String, List<Map<String, Map<String, String>>>>>
_kDispute = <String, Map<String, List<Map<String, Map<String, String>>>>>{
  '01': <String, List<Map<String, Map<String, String>>>>{
    '01-01': <Map<String, Map<String, String>>>[
      <String, Map<String, String>>{
        'dispute': <String, String>{'claim': 'c'},
        'ruling': <String, String>{'verdict': 'test_wrong', 'reasoning': 'r'},
      },
    ],
  },
};

Map<String, Object?> _entry(
  String audience, {
  String tag = 'general',
  String rule = 'a rule',
  Object? checkable = 'no',
}) => <String, Object?>{
  'audience': audience,
  'tag': tag,
  'what_went_wrong': 'it broke.',
  'rule': rule,
  'checkable': checkable,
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
  late MockGitHubRepositoryInterface github;
  late MockGitHubReporter reporter;
  late Lessons lessons;
  late List<String> briefs;
  late List<String> keys;
  late AgentOutcome Function(String key) answer;

  setUpAll(() => registerFallbackValue(roles['implementer']));

  setUp(() {
    u = RunUnit();
    agents = MockAgentLauncher();
    records = MockRunRecords();
    support = MockRunSupport();
    github = MockGitHubRepositoryInterface();
    reporter = MockGitHubReporter();
    when(() => github.findIssue(any())).thenAnswer((_) async => right(null));
    when(() => github.commentIssue(any(), any()))
        .thenAnswer((_) async => right(unit));
    when(
      () => github.createIssue(
        title: any(named: 'title'),
        body: any(named: 'body'),
        labels: any(named: 'labels'),
        assignMe: any(named: 'assignMe'),
      ),
    ).thenAnswer(
      (_) async => right(const Issue(41, 'https://issue/41', 'OPEN')),
    );
    when(() => reporter.ensureLabel(any())).thenAnswer((_) async {});
    briefs = <String>[];
    keys = <String>[];
    answer = (_) => _outcome(const <String, Object?>{'entries': <dynamic>[]});
    when(() => records.disputes()).thenReturn(const <String, Object?>{});
    when(() => records.reviewState(any())).thenReturn(null);
    when(() => support.date()).thenReturn('2026-10-01');
    when(
      () => agents.runFixed(
        key: any(named: 'key'),
        role: any(named: 'role'),
        brief: any(named: 'brief'),
        inlined: any(named: 'inlined'),
      ),
    ).thenAnswer((Invocation i) async {
      final String key = i.namedArguments[#key]! as String;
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
        environment: const <String, String>{},
        git: MockGitRepositoryInterface(),
        read: (_) => _kTemplate,
      ),
      agents: agents,
      records: records,
      support: support,
      github: github,
      reporter: reporter,
    );
  });

  test("appendLessons with no dispute or confirmed finding returns '' and launches no scribe (A12)", () async {
    u.ledger
      ..record(_launch('01-01/green', 3))
      ..record(const LedgerRow.pass(key: '01-01/green', rung: 3));

    expect(await lessons.appendLessons(), '');
    expect(keys, isEmpty);
  });

  test('an unknown audience entry is recorded as lesson_dropped; a known one is appended (A12)', () async {
    when(() => records.disputes()).thenReturn(_kDispute);
    answer = (_) => _outcome(<String, Object?>{
      'entries': <Map<String, Object?>>[
        _entry('nobody', rule: 'b'),
        _entry('implementer', rule: 'd'),
      ],
    });

    final String added = await lessons.appendLessons();

    expect(added, '- implementer: d');
    final LessonDroppedRow dropped = u.ledger
        .rows()
        .whereType<LessonDroppedRow>()
        .single;
    expect(dropped.reason, contains('nobody'));
    expect(u.ws.read(lessonsPath('implementer')), contains('**Rule:** d'));
    expect(u.ws.exists(lessonsPath('nobody')), isFalse);
  });

  test('an entry a shipped lint rule covers is recorded as lesson_dropped and '
      'never written', () async {
    when(() => records.disputes()).thenReturn(_kDispute);
    answer = (_) => _outcome(<String, Object?>{
      'entries': <Map<String, Object?>>[
        _entry('planner', rule: 'Keep names short; smriti/test-name fails.'),
        _entry('implementer', rule: 'd'),
      ],
    });

    final String added = await lessons.appendLessons();

    expect(added, '- implementer: d');
    final LessonDroppedRow dropped = u.ledger
        .rows()
        .whereType<LessonDroppedRow>()
        .single;
    expect(dropped.reason, contains('smriti/test-name'));
    expect(u.ws.exists(lessonsPath('planner')), isFalse);
  });

  test('a planner entry telling the planner to list removes.tests is '
      'recorded as lesson_dropped', () async {
    when(() => records.disputes()).thenReturn(_kDispute);
    answer = (_) => _outcome(<String, Object?>{
      'entries': <Map<String, Object?>>[
        _entry('planner', rule: 'List the old name under `removes.tests`.'),
        _entry('implementer', rule: 'List it under `removes.tests` too.'),
      ],
    });

    final String added = await lessons.appendLessons();

    expect(added, '- implementer: List it under `removes.tests` too.');
    final LessonDroppedRow dropped = u.ledger
        .rows()
        .whereType<LessonDroppedRow>()
        .single;
    expect(dropped.reason, contains('removes.tests'));
    expect(u.ws.exists(lessonsPath('planner')), isFalse);
  });

  test('a lessons file over the cap is merged by wrapup/lessons-merge before '
      'any file is written (A12)', () async {
    final String seeded =
        '# Lessons: planner\n'
        '${<String>[for (int i = 0; i < lessonsFileCap; i++) _entryLine(i)].join('\n')}\n';
    u.ws.write(lessonsPath('planner'), seeded);
    when(() => records.disputes()).thenReturn(_kDispute);
    final Map<String, Object?> seenAtMerge = <String, Object?>{};
    answer = (String key) {
      if (key == 'wrapup/lessons-merge') {
        seenAtMerge['planner'] = u.ws.read(lessonsPath('planner'));
        seenAtMerge['implementer'] = u.ws.exists(lessonsPath('implementer'));
        return _outcome(<String, Object?>{
          'text': '- **2026-01-01** · [general] merged. **Rule:** m.',
        });
      }
      return _outcome(<String, Object?>{
        'entries': <Map<String, Object?>>[
          _entry('planner', rule: 'new planner rule'),
          _entry('implementer', rule: 'new implementer rule'),
        ],
      });
    };

    await lessons.appendLessons();

    expect(keys, <String>['wrapup/lessons', 'wrapup/lessons-merge']);
    expect(seenAtMerge['planner'], seeded);
    expect(seenAtMerge['implementer'], isFalse);
    final String planner = u.ws.read(lessonsPath('planner'));
    expect(planner, contains('**Rule:** m.'));
    expect(planner, isNot(contains('r0.')));
    expect(
      u.ws.read(lessonsPath('implementer')),
      contains('new implementer rule'),
    );
  });

  test("a pass above the first launched rung adds a needed-rung note to the scribe's brief (A12)", () async {
    u.ledger
      ..record(_launch('01-01/green', 2))
      ..record(_launch('01-01/green', 4))
      ..record(
        const LedgerRow.pass(key: '01-01/green', rung: 4, lastFailure: 'boom'),
      );

    await lessons.appendLessons();

    expect(keys, <String>['wrapup/lessons']);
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
    when(() => records.disputes()).thenReturn(_kDispute);
    answer = (_) => _outcome(<String, Object?>{
      'entries': <Map<String, Object?>>[
        _entry('reviewer', tag: 'not-a-tag', rule: 'r'),
      ],
    });

    await lessons.appendLessons();

    final String written = u.ws.read(lessonsPath('reviewer'));
    expect(written, contains('[general] [checkable: no] it broke.'));
    expect(written, isNot(contains('not-a-tag')));
  });

  test('a pass at the first launched rung is not a hard phase, so no note '
      'reaches the scribe (A12)', () async {
    u.ledger
      ..record(_launch('01-01/green', 2))
      ..record(const LedgerRow.pass(key: '01-01/green', rung: 2));

    expect(await lessons.appendLessons(), '');
    expect(keys, isEmpty);
  });

  test('the needed-rung note measures from the lowest rung launched, whatever '
      'the order (A12)', () async {
    u.ledger
      ..record(_launch('01-01/green', 3))
      ..record(_launch('01-01/green', 1))
      ..record(
        const LedgerRow.pass(key: '01-01/green', rung: 2, lastFailure: 'boom'),
      );

    await lessons.appendLessons();

    expect(
      briefs.single,
      contains('01-01/green needed rung 2 (started at 1): boom'),
    );
  });

  test('a new entry is appended after the lessons file already on disk, '
      'keeping its lines (A12)', () async {
    u.ws.write(lessonsPath('planner'), '# Lessons: planner\n- old line\n');
    when(() => records.disputes()).thenReturn(_kDispute);
    answer = (_) => _outcome(<String, Object?>{
      'entries': <Map<String, Object?>>[
        _entry('planner', rule: 'new planner rule'),
      ],
    });

    await lessons.appendLessons();

    final String written = u.ws.read(lessonsPath('planner'));
    expect(
      written,
      startsWith('# Lessons: planner\n- old line\n- **2026-10-01**'),
    );
    expect(written, contains('**Rule:** new planner rule'));
    expect(written, endsWith('\n'));
  });

  String docOf(int n) =>
      '# Lessons: planner\n'
      '${<String>[for (int i = 0; i < n; i++) _entryLine(i)].join('\n')}\n';

  String mergedOf(Iterable<String> lines) =>
      '# Lessons: planner\n${lines.join('\n')}\n';

  test(
    'a merge still over the cap keeps its newest cap entries (A27)',
    () async {
      answer = (_) => _outcome(<String, Object?>{
        'text': <String>[for (int i = 10; i < 14; i++) _entryLine(i)]
            .join('\n'),
      });

      expect(
        await lessons.capLessons(docOf(5), cap: 3),
        mergedOf(<String>[for (int i = 11; i < 14; i++) _entryLine(i)]),
      );
      expect(keys, <String>['wrapup/lessons-merge']);
    },
  );

  test('a merge that returns no fewer entries keeps the newest cap entries '
      'of the document (A27)', () async {
    answer = (_) => _outcome(<String, Object?>{
      'text': <String>[for (int i = 10; i < 15; i++) _entryLine(i)].join('\n'),
    });

    expect(
      await lessons.capLessons(docOf(5), cap: 3),
      mergedOf(<String>[for (int i = 2; i < 5; i++) _entryLine(i)]),
    );
  });

  test('a merged line without a known tag is dropped (A27)', () async {
    answer = (_) => _outcome(<String, Object?>{
      'text': <String>[
        '- **2026-01-01** · [nope] bad. **Rule:** x.',
        for (int i = 10; i < 13; i++) _entryLine(i),
      ].join('\n'),
    });

    expect(
      await lessons.capLessons(docOf(5), cap: 3),
      mergedOf(<String>[for (int i = 10; i < 13; i++) _entryLine(i)]),
    );
  });

  test('a document within the cap is kept unchanged and costs no merge '
      '(A27)', () async {
    final String doc = docOf(3);

    expect(await lessons.capLessons(doc, cap: 3), doc);
    expect(keys, isEmpty);
  });

  test('a merge that fits under the cap is kept whole, not cut to the cap '
      '(A27)', () async {
    answer = (_) => _outcome(<String, Object?>{
      'text': <String>[for (int i = 10; i < 12; i++) _entryLine(i)].join('\n'),
    });

    expect(
      await lessons.capLessons(docOf(5), cap: 3),
      mergedOf(<String>[for (int i = 10; i < 12; i++) _entryLine(i)]),
    );
  });

  group('word cap', () {
    String wordDoc(int n) =>
        '# Lessons: planner\n${<String>[for (int i = 0; i < n; i++) _entryLine(i)].join('\n')}\n';

    test(
      'a document under both caps is untouched and costs no merge',
      () async {
        final String doc = wordDoc(3);

        expect(await lessons.capLessons(doc, wordCap: 100), doc);
        expect(keys, isEmpty);
      },
    );

    test('a document over the word cap with few entries triggers the scribe, '
        'whose brief states both caps', () async {
      answer = (_) => _outcome(<String, Object?>{'text': _entryLine(9)});

      final String result = await lessons.capLessons(wordDoc(3), wordCap: 10);

      expect(keys, <String>['wrapup/lessons-merge']);
      expect(result, mergedOf(<String>[_entryLine(9)]));
      expect(briefs.single, contains('$lessonsFileCap'));
      expect(briefs.single, contains('10'));
      expect(briefs.single, contains('[checkable:'));
    });

    test('the default word cap is the lessonsWordCap constant', () {
      expect(lessonsWordCap, 1000);
    });

    test('an unusable merge drops the oldest entries until the word cap '
        'holds', () async {
      answer = (_) => _outcome(const <String, Object?>{'text': ''});

      final String result = await lessons.capLessons(wordDoc(5), wordCap: 25);

      expect(
        result,
        mergedOf(<String>[for (int i = 2; i < 5; i++) _entryLine(i)]),
      );
    });

    test('a merge that is still over the word cap also drops the oldest '
        'entries', () async {
      answer = (_) => _outcome(<String, Object?>{
        'text': <String>[for (int i = 10; i < 14; i++) _entryLine(i)]
            .join('\n'),
      });

      final String result = await lessons.capLessons(wordDoc(5), wordCap: 25);

      expect(
        result,
        mergedOf(<String>[for (int i = 11; i < 14; i++) _entryLine(i)]),
      );
    });
  });

  group('checkable and lint candidates', () {
    const String prefix = 'Lint candidate: ';

    void seedDispute(List<Map<String, Object?>> entries) {
      when(() => records.disputes()).thenReturn(_kDispute);
      answer = (_) => _outcome(<String, Object?>{'entries': entries});
    }

    test('the rendered line carries the checkable marker', () async {
      seedDispute(<Map<String, Object?>>[
        _entry('reviewer', rule: 'r1', checkable: 'yes'),
        _entry('planner', rule: 'r2'),
      ]);

      await lessons.appendLessons();

      expect(
        u.ws.read(lessonsPath('reviewer')),
        contains('[general] [checkable: yes] it broke. **Rule:** r1'),
      );
      expect(
        u.ws.read(lessonsPath('planner')),
        contains('[general] [checkable: no] it broke. **Rule:** r2'),
      );
    });

    test('a missing or invalid checkable renders no', () async {
      seedDispute(<Map<String, Object?>>[
        _entry('reviewer', rule: 'r1', checkable: 'maybe'),
        <String, Object?>{
          'audience': 'planner',
          'tag': 'general',
          'what_went_wrong': 'it broke.',
          'rule': 'r2',
        },
      ]);

      await lessons.appendLessons();

      expect(u.ws.read(lessonsPath('reviewer')), contains('[checkable: no]'));
      expect(u.ws.read(lessonsPath('planner')), contains('[checkable: no]'));
      verifyNever(() => github.findIssue(any()));
    });

    test('a yes entry with no existing issue creates a lint-candidate '
        'issue', () async {
      seedDispute(<Map<String, Object?>>[
        _entry(
          'implementer',
          rule: 'Never import data from presentation. Also be nice.',
          checkable: 'yes',
        ),
      ]);

      await lessons.appendLessons();

      final List<dynamic> found = verify(() => github.findIssue(captureAny()))
          .captured;
      final List<dynamic> created = verify(
        () => github.createIssue(
          title: captureAny(named: 'title'),
          body: captureAny(named: 'body'),
          labels: captureAny(named: 'labels'),
          assignMe: any(named: 'assignMe'),
        ),
      ).captured;
      final String title = created[0] as String;
      final String body = created[1] as String;
      expect(found.single, title);
      expect(title, startsWith('${prefix}Never import data from presentation'));
      expect(title, isNot(contains('Also be nice')));
      expect(created[2], <String>['lint-candidate']);
      expect(body, contains('[checkable: yes]'));
      expect(body, contains('implementer'));
      expect(body, contains(u.ctx.topic));
      expect(body, contains(u.ctx.tag));
      verify(() => reporter.ensureLabel('lint-candidate')).called(1);
      verifyNever(() => github.commentIssue(any(), any()));
    });

    test('the issue title keeps at most 80 characters of the rule', () async {
      seedDispute(<Map<String, Object?>>[
        _entry('implementer', rule: 'x' * 200, checkable: 'yes'),
      ]);

      await lessons.appendLessons();

      final String title =
          verify(
                () => github.createIssue(
                  title: captureAny(named: 'title'),
                  body: any(named: 'body'),
                  labels: any(named: 'labels'),
                  assignMe: any(named: 'assignMe'),
                ),
              ).captured.single
              as String;
      expect(title, startsWith(prefix));
      expect(title.length, lessThanOrEqualTo(prefix.length + 80));
    });

    test('a yes entry with an existing issue comments on it instead', () async {
      when(() => github.findIssue(any())).thenAnswer(
        (_) async => right(const Issue(77, 'https://issue/77', 'OPEN')),
      );
      seedDispute(<Map<String, Object?>>[
        _entry('reviewer', rule: 'Do X.', checkable: 'yes'),
      ]);

      await lessons.appendLessons();

      final String body =
          verify(() => github.commentIssue(77, captureAny())).captured.single
              as String;
      expect(body, contains('[checkable: yes]'));
      expect(body, contains('reviewer'));
      verifyNever(
        () => github.createIssue(
          title: any(named: 'title'),
          body: any(named: 'body'),
          labels: any(named: 'labels'),
          assignMe: any(named: 'assignMe'),
        ),
      );
    });

    test('a no entry never touches GitHub', () async {
      seedDispute(<Map<String, Object?>>[_entry('reviewer', rule: 'Do X.')]);

      await lessons.appendLessons();

      verifyZeroInteractions(github);
      verifyZeroInteractions(reporter);
    });

    test('a GitHub failure still writes the lesson', () async {
      when(() => github.findIssue(any()))
          .thenAnswer((_) async => left(const Failure.gate('boom')));
      seedDispute(<Map<String, Object?>>[
        _entry('reviewer', rule: 'Do X.', checkable: 'yes'),
      ]);

      final String added = await lessons.appendLessons();

      expect(added, '- reviewer: Do X.');
      expect(u.ws.read(lessonsPath('reviewer')), contains('**Rule:** Do X.'));
    });

    test('a thrown GitHub error still writes the lesson', () async {
      when(() => github.findIssue(any())).thenThrow(Exception('net down'));
      seedDispute(<Map<String, Object?>>[
        _entry('reviewer', rule: 'Do X.', checkable: 'yes'),
      ]);

      await lessons.appendLessons();

      expect(u.ws.read(lessonsPath('reviewer')), contains('**Rule:** Do X.'));
    });
  });

  group('proposed rule findings open lint candidates', () {
    const String candidateTitle =
        'Lint candidate: smriti/new-check (proposed rule)';

    Finding finding(
      String id, {
      String category = 'tests',
      String title = 'T',
      String file = 'a.dart',
      String body = 'B',
      String? rule = 'smriti/new-check',
      bool refuted = false,
    }) => Finding(
      id: id,
      refuted: refuted,
      challenged: true,
      data: <String, Object?>{
        'title': title,
        'file': file,
        'category': category,
        'body': body,
        'rule': ?rule,
      },
    );

    void seedReview(String stage, List<Finding> findings) {
      when(() => records.reviewState(stage))
          .thenReturn(ReviewState(findings: findings));
    }

    test('one confirmed quality finding with a proposed rule creates a '
        'lint-candidate issue', () async {
      seedReview('quality', <Finding>[finding('Q1')]);

      await lessons.appendLessons();

      final List<dynamic> created = verify(
        () => github.createIssue(
          title: captureAny(named: 'title'),
          body: captureAny(named: 'body'),
          labels: captureAny(named: 'labels'),
          assignMe: any(named: 'assignMe'),
        ),
      ).captured;
      expect(created[0], candidateTitle);
      expect(created[2], <String>['lint-candidate']);
      final String body = created[1] as String;
      expect(body, contains('Q1 tests: T (a.dart) — B'));
      expect(body, contains('Topic: ${u.ctx.topic}'));
      expect(body, contains('Chain: ${u.ctx.tag}'));
      verify(() => github.findIssue(candidateTitle)).called(1);
      verify(() => reporter.ensureLabel('lint-candidate')).called(1);
    });

    test(
      'a proposed rule with an existing issue comments on it instead',
      () async {
        when(() => github.findIssue(any())).thenAnswer(
          (_) async => right(const Issue(77, 'https://issue/77', 'OPEN')),
        );
        seedReview('quality', <Finding>[finding('Q1')]);

        await lessons.appendLessons();

        final String body =
            verify(() => github.commentIssue(77, captureAny())).captured.single
                as String;
        expect(body, contains('Q1 tests: T (a.dart) — B'));
        verifyNever(
          () => github.createIssue(
            title: any(named: 'title'),
            body: any(named: 'body'),
            labels: any(named: 'labels'),
            assignMe: any(named: 'assignMe'),
          ),
        );
        verifyNever(() => reporter.ensureLabel(any()));
      },
    );

    test('two findings with the same proposed rule open one issue listing '
        'both', () async {
      seedReview('spec', <Finding>[
        finding(
          'S1',
          category: 'correctness',
          title: 'S',
          file: 'b.dart',
          body: 'SB',
        ),
      ]);
      seedReview('quality', <Finding>[finding('Q1')]);

      await lessons.appendLessons();

      final List<dynamic> created = verify(
        () => github.createIssue(
          title: captureAny(named: 'title'),
          body: captureAny(named: 'body'),
          labels: any(named: 'labels'),
          assignMe: any(named: 'assignMe'),
        ),
      ).captured;
      expect(created, hasLength(2));
      expect(created[0], candidateTitle);
      final String body = created[1] as String;
      expect(body, contains('S1 correctness: S (b.dart) — SB'));
      expect(body, contains('Q1 tests: T (a.dart) — B'));
    });

    test('a proposed rule that prefixes an existing candidate title opens '
        'its own issue', () async {
      const String longer =
          'Lint candidate: smriti/no-null-assert (proposed rule)';
      when(() => github.findIssue(any())).thenAnswer((Invocation inv) async {
        final String query = inv.positionalArguments.single as String;
        return right(
          longer.startsWith(query) ? const Issue(9, 'u', 'OPEN') : null,
        );
      });
      seedReview('quality', <Finding>[finding('Q1', rule: 'smriti/no-null')]);

      await lessons.appendLessons();

      verifyNever(() => github.commentIssue(any(), any()));
      final List<dynamic> created = verify(
        () => github.createIssue(
          title: captureAny(named: 'title'),
          body: any(named: 'body'),
          labels: any(named: 'labels'),
          assignMe: any(named: 'assignMe'),
        ),
      ).captured;
      expect(created.single, 'Lint candidate: smriti/no-null (proposed rule)');
    });

    test('shipped, judgment and empty rules make no GitHub calls', () async {
      seedReview('quality', <Finding>[
        finding('Q1', rule: 'smriti/clock'),
        finding('Q2', rule: 'judgment'),
        finding('Q3', rule: null),
      ]);

      await lessons.appendLessons();

      verifyZeroInteractions(github);
      verifyZeroInteractions(reporter);
    });

    test(
      'a refuted finding with a proposed rule makes no GitHub calls',
      () async {
        seedReview('quality', <Finding>[finding('Q1', refuted: true)]);

        await lessons.appendLessons();

        verifyZeroInteractions(github);
        verifyZeroInteractions(reporter);
      },
    );

    test(
      'a thrown findIssue error is logged and appendLessons completes',
      () async {
        when(() => github.findIssue(any())).thenThrow(Exception('net down'));
        seedReview('quality', <Finding>[finding('Q1')]);

        await expectLater(lessons.appendLessons(), completes);
      },
    );
  });
}
