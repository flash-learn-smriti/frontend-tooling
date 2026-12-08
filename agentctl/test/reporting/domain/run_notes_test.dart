import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/pr_body.dart';
import 'package:agentctl/src/reporting/domain/run_notes.dart';
import 'package:agentctl/src/reporting/domain/run_stats.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io_shell.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/data/system_clock.dart';
import 'package:agentctl/src/workspace/domain/templates.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

Map<String, Object?> _gate(String gate, {bool ok = false, String? summary}) =>
    <String, Object?>{
      'kind': 'gate',
      'gate': gate,
      'ok': ok,
      'summary': summary ?? '$gate ✘',
    };

Map<Object?, Object?> _frontmatter(String note) =>
    loadYaml(note.split('---\n')[1]) as Map<Object?, Object?>;

final DateTime _kT0 = DateTime.utc(2026, 10, 4, 8);

Ledger _ledgerOf(Directory dir, List<(num, Map<String, Object?>)> records) {
  final String path = p.join(dir.path, 'chain-05.jsonl');
  File(path).writeAsStringSync(
    <String>[
      for (final (num at, Map<String, Object?> r) in records)
        jsonEncode(<String, Object?>{
          'ts': _kT0
              .add(Duration(seconds: (at * 60).round()))
              .toIso8601String(),
          ...r,
        }),
    ].map((String l) => '$l\n').join(),
  );
  return Ledger(path, files: const IoFileStore(), clock: const SystemClock());
}

Map<String, Object?> _launch(
  String key,
  String role, {
  int rung = 1,
  int attempt = 1,
  String subtype = 'success',
  Usage usage = const Usage(input: 10, output: 5, cacheRead: 100),
  int ms = 60000,
}) => <String, Object?>{
  'kind': 'agent',
  'key': key,
  'role': role,
  'rung': rung,
  'attempt': attempt,
  'model': 'sonnet',
  'effort': 'high',
  'subtype': subtype,
  'turns': 4,
  'duration_ms': ms,
  'usage': usage.toJson(),
  'cost_usd': 0.1,
  'context': <String, int>{'first': 1000, 'peak': 5000},
};

Map<String, Object?> _gateRun(String gate, int seconds, {bool ok = true}) =>
    <String, Object?>{
      'kind': 'gate',
      'gate': gate,
      'ok': ok,
      'summary': '$gate ${ok ? 'ok' : 'failed'}',
      'seconds': seconds,
    };

List<RunFailure> _failuresIn(
  List<Map<String, Object?>> records, {
  required String topic,
  required String chain,
}) => failuresIn(
  records.map(LedgerRow.fromJson).toList(),
  topic: topic,
  chain: chain,
);

String _noteOf(
  Ledger ledger, {
  Map<String, ReviewTally> review = const <String, ReviewTally>{},
}) => chainRunNote(
  topic: 't',
  chain: '05',
  finished: DateTime.utc(2026, 10, 4, 12),
  ledger: ledger,
  costTable: '| cost table |',
  failures: failuresIn(ledger.rows(), topic: 't', chain: '05'),
  review: review,
  now: _kT0.add(const Duration(hours: 5)),
);

Map<String, Object?> _mutation(
  String key,
  int tried,
  int survivors,
  int seconds,
) => <String, Object?>{
  'kind': 'mutation',
  'key': key,
  'hunks_tried': tried,
  'survivors': survivors,
  'seconds': seconds,
};

void main() {
  group('survivors', () {
    test('the table lists hunks tried, survivors and minutes per step', () {
      final String table = survivorsTable(<MutationRow>[
        const MutationRow(
          key: '05-01/mutation',
          hunksTried: 4,
          survivors: 1,
          seconds: 90,
        ),
        const MutationRow(
          key: '05-02/mutation',
          hunksTried: 3,
          survivors: 0,
          seconds: 60,
        ),
      ]);
      expect(table.split('\n'), <String>[
        '| Step | Hunks tried | Survivors | Skipped | Minutes |',
        '| --- | ---: | ---: | ---: | ---: |',
        '| 05-01/mutation | 4 | 1 | 0 | 1.5 |',
        '| 05-02/mutation | 3 | 0 | 0 | 1.0 |',
      ]);
    });

    test('the table shows the skipped count of a row with skipped hunks', () {
      final String table = survivorsTable(<MutationRow>[
        const MutationRow(
          key: '05-03/mutation',
          hunksTried: 5,
          survivors: 2,
          seconds: 120,
          skipped: 7,
        ),
      ]);
      expect(table.split('\n'), <String>[
        '| Step | Hunks tried | Survivors | Skipped | Minutes |',
        '| --- | ---: | ---: | ---: | ---: |',
        '| 05-03/mutation | 5 | 2 | 7 | 2.0 |',
      ]);
    });

    test('an empty table says no hunk was mutated', () {
      expect(survivorsTable(const <MutationRow>[]), '_No hunk was mutated._');
    });

    test('the run note shows a Survivors section after Disputes with the '
        'per-chain count in the frontmatter', () {
      final Directory dir = Directory.systemTemp.createTempSync('rn_surv_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final Ledger ledger = _ledgerOf(dir, <(num, Map<String, Object?>)>[
        (
          0,
          <String, Object?>{
            'kind': 'ruling',
            'step': '05-01',
            'verdict': 'test_wrong',
          },
        ),
        (1, _mutation('05-01/mutation', 4, 1, 90)),
        (2, _mutation('05-02/mutation', 3, 2, 30)),
      ]);
      final String note = chainRunNote(
        topic: 't',
        chain: '05',
        finished: DateTime.utc(2026, 10, 4, 12),
        ledger: ledger,
        costTable: '| cost table |',
        failures: const <RunFailure>[],
        now: _kT0.add(const Duration(hours: 5)),
      );
      expect(_frontmatter(note)['mutation_survivors'], 3);
      final int disputes = note.indexOf('## Disputes');
      final int survivors = note.indexOf('## Survivors');
      expect(disputes, isNonNegative);
      expect(survivors, greaterThan(disputes));
      expect(survivors, lessThan(note.indexOf('## Failures')));
      expect(note, contains('| 05-01/mutation | 4 | 1 | 0 | 1.5 |'));
      expect(note, contains('| 05-02/mutation | 3 | 2 | 0 | 0.5 |'));
      expect(note, contains('| 05-01 | test_wrong |'));
    });

    test('a chain without a mutation row shows the empty line and zero '
        'survivors', () {
      final Directory dir = Directory.systemTemp.createTempSync('rn_surv0_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final Ledger ledger = _ledgerOf(dir, <(num, Map<String, Object?>)>[
        (0, <String, Object?>{'kind': 'run_start'}),
      ]);
      final String note = _noteOf(ledger);
      expect(_frontmatter(note)['mutation_survivors'], 0);
      expect(note, contains('## Survivors\n\n_No hunk was mutated._'));
    });
  });

  group('failuresIn', () {
    test('groups failed gates by gate and unit, keeping the first cause', () {
      final List<RunFailure> f = _failuresIn(
        <Map<String, Object?>>[
          _gate('check t 05-02', summary: '1 planned case(s) missing'),
          _gate('check t 05-02', summary: '1 planned case(s) missing'),
          _gate('check t 05-02', summary: 'changes outside feature_deck'),
          _gate('check t 05-02', ok: true),
          _gate('polish t 05-01 --verify', summary: '2 analyzer diagnostic(s)'),
        ],
        topic: 't',
        chain: '05',
      );
      expect(
        <String>[
          for (final RunFailure x in f)
            '${x.gate}@${x.where} ×${x.count}: ${x.cause}',
        ],
        <String>[
          'check@05-02 ×3: 1 planned case(s) missing',
          'polish --verify@05-01 ×1: 2 analyzer diagnostic(s)',
        ],
      );
      expect(f.first.lastCause, 'changes outside feature_deck');
    });

    test('names a goal by its id and a chain-wide gate "chain"', () {
      final List<RunFailure> f = _failuresIn(
        <Map<String, Object?>>[
          _gate('goal t 05 G1 --base=abc'),
          _gate('chain-gate t 05 --base=abc'),
          _gate('bench t'),
        ],
        topic: 't',
        chain: '05',
      );
      expect(
        <String>[for (final RunFailure x in f) '${x.gate}@${x.where}'],
        <String>['goal@G1', 'chain-gate@chain', 'bench@chain'],
      );
    });

    test('places a gate by its recorded unit of work', () {
      final List<RunFailure> f = _failuresIn(
        <Map<String, Object?>>[
          <String, Object?>{
            ..._gate('pin t packages/demo --base=abc'),
            'key': 'review/spec/S1-pin',
          },
          <String, Object?>{..._gate('check t 05-02'), 'key': '05-02/check'},
          <String, Object?>{
            ..._gate('chain-gate t 05 --base=abc'),
            'key': 'chain-gate',
          },
          <String, Object?>{
            ..._gate('goal t 05 G1 --base=abc'),
            'key': 'goal/G1',
          },
        ],
        topic: 't',
        chain: '05',
      );
      expect(
        <String>[for (final RunFailure x in f) '${x.gate}@${x.where}'],
        <String>[
          'pin@review/spec/S1',
          'check@05-02',
          'chain-gate@chain',
          'goal@goal/G1',
        ],
      );
    });

    test('lists every halt after the gates, with its reason', () {
      final List<RunFailure> f = _failuresIn(
        <Map<String, Object?>>[
          <String, Object?>{
            'kind': 'halt',
            'where': '05-02/check',
            'reason': 'out of scope',
          },
          _gate('red t 05-01'),
          <String, Object?>{
            'kind': 'halt',
            'where': '05-02/check',
            'reason': 'out of scope',
          },
        ],
        topic: 't',
        chain: '05',
      );
      expect(
        <String>[for (final RunFailure x in f) '${x.kind} ${x.where}'],
        <String>['gate 05-01', 'halt 05-02/check', 'halt 05-02/check'],
      );
    });
  });

  test('the chain note carries its cost in the frontmatter', () {
    final Directory dir = Directory.systemTemp.createTempSync('run_notes_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final Ledger ledger = Ledger(
      p.join(dir.path, 'chain-05.jsonl'),
      files: const IoFileStore(),
      clock: const SystemClock(),
    );
    void agent(String key, String model, double cost) => ledger.record(
      LedgerRow.fromJson(<String, Object?>{
        'kind': 'agent',
        'key': key,
        'turns': 1,
        'model': model,
        'cost_usd': cost,
        'usage': const Usage(input: 1000000, output: 250000).toJson(),
      }),
    );
    agent('05-01/red', 'sonnet', 0.5);
    agent('05-01/red/diagnosis', 'opus', 1.25);
    agent('review/spec/05-01', 'sonnet', 0.25);
    ledger
      ..record(
        LedgerRow.fromJson(<String, Object?>{
          'kind': 'pass',
          'key': '05-01/red',
          'rung': 5,
        }),
      )
      ..record(LedgerRow.fromJson(_gate('red t 05-01')));
    final List<RunFailure> failures = failuresIn(
      ledger.rows(),
      topic: 't',
      chain: '05',
    );
    final String note = chainRunNote(
      topic: 't',
      chain: '05',
      finished: DateTime.utc(2026, 9, 30, 12),
      ledger: ledger,
      costTable: '| cost table |',
      failures: failures,
    );
    expect(_frontmatter(note), <String, Object>{
      'tags': <String>['chain-run'],
      'topic': 't',
      'chain': '05',
      'finished': '2026-09-30',
      'cost_usd': 2.0,
      'tokens_m': 3.75,
      'tokens': 3750000,
      'tokens_input': 3000000,
      'tokens_output': 750000,
      'tokens_cache_read': 0,
      'tokens_cache_write': 0,
      'agent_runs': 3,
      'opus_cost_usd': 1.25,
      'review_cost_usd': 0.25,
      'gate_failures': 1,
      'halts': 0,
      'max_rung': 5,
      'runs': 0,
      'active_minutes': 0.0,
      'halted_minutes': 0.0,
      'slept_minutes': 0.0,
      'gate_minutes': 0.0,
      'deferred_findings': 0,
      'overrides': 0,
      'mutation_survivors': 0,
    });
    expect(note, contains('| cost table |'));
    expect(note, contains('| gate | 05-01 | red | 1 | red t 05-01 ✘ |  |'));
  });

  test('each failure gets a note named after where it happened', () {
    final Map<String, String> notes = failureNotes(
      topic: 't',
      chain: '05',
      finished: DateTime.utc(2026, 9, 30),
      failures: _failuresIn(
        <Map<String, Object?>>[
          _gate('polish t 05-01 --verify', summary: 'says: "x" | y'),
          <String, Object?>{
            'kind': 'halt',
            'where': '05-02/check',
            'reason': 'a',
          },
          <String, Object?>{
            'kind': 'halt',
            'where': '05-02/check',
            'reason': 'b',
          },
        ],
        topic: 't',
        chain: '05',
      ),
    );
    expect(notes.keys, <String>[
      '05-01-polish-verify.md',
      'halt-05-02-check.md',
      'halt-05-02-check-2.md',
    ]);
    expect(_frontmatter(notes['05-01-polish-verify.md']!), <String, Object>{
      'tags': <String>['run-failure'],
      'topic': 't',
      'chain': '05',
      'finished': '2026-09-30',
      'kind': 'gate',
      'where': '05-01',
      'gate': 'polish --verify',
      'failures': 1,
      'cause': 'says: "x" | y',
    });
    expect(_frontmatter(notes['halt-05-02-check-2.md']!)['cause'], 'b');
  });

  group('run times', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('run_notes_'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('active time sums run spans, halted time is the gaps between them, '
        'slept time the usage-limit sleeps', () {
      final Ledger ledger = _ledgerOf(dir, <(num, Map<String, Object?>)>[
        (0, <String, Object?>{'kind': 'run_start'}),
        (10, <String, Object?>{'kind': 'sleep', 'seconds': 300}),
        (30, <String, Object?>{'kind': 'run_end', 'exit': 1}),
        (90, <String, Object?>{'kind': 'run_start'}),
        (120, <String, Object?>{'kind': 'run_end', 'exit': 0}),
      ]);
      final RunTimes t = runTimes(ledger.rows());
      expect(t.runs, 2);
      expect(t.halted, const Duration(minutes: 60));
      expect(t.slept, const Duration(minutes: 5));
      expect(
        t.active,
        const Duration(minutes: 55),
        reason: 'spans minus sleep',
      );
    });

    test('a run that died without run_end ends at its last record', () {
      final Ledger ledger = _ledgerOf(dir, <(num, Map<String, Object?>)>[
        (0, <String, Object?>{'kind': 'run_start'}),
        (20, _gateRun('red', 30)),
        (200, <String, Object?>{'kind': 'run_start'}),
        (230, <String, Object?>{'kind': 'run_end', 'exit': 0}),
      ]);
      final RunTimes t = runTimes(ledger.rows());
      expect(t.active, const Duration(minutes: 50));
      expect(t.halted, const Duration(minutes: 180));
    });

    test('the run still going ends at now', () {
      final Ledger ledger = _ledgerOf(dir, <(num, Map<String, Object?>)>[
        (0, <String, Object?>{'kind': 'run_start'}),
        (10, _gateRun('red', 30)),
      ]);
      final RunTimes t = runTimes(
        ledger.rows(),
        now: _kT0.add(const Duration(minutes: 45)),
      );
      expect(t.active, const Duration(minutes: 45));
    });

    test('a ledger from before run records has none', () {
      final Ledger ledger = _ledgerOf(dir, <(num, Map<String, Object?>)>[
        (0, _gateRun('red', 30)),
      ]);
      expect(runTimes(ledger.rows()).runs, 0);
    });
  });

  group('the chain note, from the whole ledger', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('run_notes_'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('has one launch row per agent record, two sessions on one rung '
        'included', () {
      final Ledger ledger = _ledgerOf(dir, <(num, Map<String, Object?>)>[
        (0, _launch('05-01/red', 'test-writer')),
        (1, _launch('05-01/red', 'test-writer', attempt: 2)),
        (2, _launch('05-01/green', 'implementer', rung: 2, subtype: 'timeout')),
      ]);
      final String note = _noteOf(ledger);
      final List<String> rows = <String>[
        for (final String l in note.split('\n'))
          if (l.startsWith('| 05-01/')) l,
      ];
      expect(rows, hasLength(3));
      expect(
        rows.first,
        contains(
          '| 05-01/red | test-writer | sonnet high | 1 | 1 | success | 4 | 115 | 5.0k | 1.0 |',
        ),
      );
      expect(rows[1], contains('| 1 | 2 | success |'));
      expect(rows.last, contains('| 2 | 1 | timeout |'));
      expect(_frontmatter(note)['agent_runs'], 3);
    });

    test('splits tokens, and the split sums to the total', () {
      final Ledger ledger = _ledgerOf(dir, <(num, Map<String, Object?>)>[
        (
          0,
          _launch(
            'a/red',
            'test-writer',
            usage: const Usage(
              input: 1,
              output: 2,
              cacheRead: 30,
              cacheWrite: 4,
            ),
          ),
        ),
        (
          1,
          _launch(
            'a/green',
            'implementer',
            usage: const Usage(
              input: 10,
              output: 20,
              cacheRead: 300,
              cacheWrite: 40,
            ),
          ),
        ),
      ]);
      final Map<Object?, Object?> fm = _frontmatter(_noteOf(ledger));
      expect(fm['tokens'], 407);
      expect(fm['tokens_input'], 11);
      expect(fm['tokens_output'], 22);
      expect(fm['tokens_cache_read'], 330);
      expect(fm['tokens_cache_write'], 44);
      expect(
        (fm['tokens_input']! as int) +
            (fm['tokens_output']! as int) +
            (fm['tokens_cache_read']! as int) +
            (fm['tokens_cache_write']! as int),
        fm['tokens'],
      );
    });

    test('tabulates every gate run, passes included', () {
      final Ledger ledger = _ledgerOf(dir, <(num, Map<String, Object?>)>[
        (0, _gateRun('red t 05-01', 30)),
        (1, _gateRun('red t 05-02', 90, ok: false)),
        (2, _gateRun('red t 05-02', 60)),
        (
          3,
          <String, Object?>{
            ..._gateRun('chain-gate t 05 --base=x', 600),
            'packages_run': 4,
            'packages_cached': 2,
          },
        ),
      ]);
      final String note = _noteOf(ledger);
      expect(note, contains('## Gates'));
      expect(note, contains('| red | 3 | 1 | 3.0 | 1.5 |'));
      expect(note, contains('| chain-gate | 1 | 0 | 10.0 | 10.0 | 4 | 2 |'));
      expect(_frontmatter(note)['gate_minutes'], 13.0);
    });

    test('puts run times in the frontmatter', () {
      final Ledger ledger = _ledgerOf(dir, <(num, Map<String, Object?>)>[
        (0, <String, Object?>{'kind': 'run_start'}),
        (30, <String, Object?>{'kind': 'run_end', 'exit': 1}),
        (90, <String, Object?>{'kind': 'run_start'}),
        (120, <String, Object?>{'kind': 'run_end', 'exit': 0}),
        (121, <String, Object?>{'kind': 'halt', 'where': 'x', 'reason': 'r'}),
      ]);
      final Map<Object?, Object?> fm = _frontmatter(_noteOf(ledger));
      expect(fm['runs'], 2);
      expect(fm['active_minutes'], 60.0);
      expect(fm['halted_minutes'], 60.0);
      expect(fm['slept_minutes'], 0.0);
      expect(fm['halts'], 1);
    });

    test('max_rung is the highest rung that passed, not the highest tried', () {
      final Ledger ledger = _ledgerOf(dir, <(num, Map<String, Object?>)>[
        (0, _launch('05-01/green', 'implementer', rung: 5)),
        (1, <String, Object?>{'kind': 'pass', 'key': '05-01/green', 'rung': 3}),
        (2, <String, Object?>{'kind': 'pass', 'key': '05-02/red', 'rung': 1}),
      ]);
      expect(_frontmatter(_noteOf(ledger))['max_rung'], 3);
    });

    test('counts deferred findings and overrides, and tabulates the review '
        'and the disputes', () {
      final Ledger ledger = _ledgerOf(dir, <(num, Map<String, Object?>)>[
        (
          0,
          <String, Object?>{
            'kind': 'deferred',
            'stage': 'quality',
            'id': 'B1',
            'reason': 'x',
          },
        ),
        (
          1,
          <String, Object?>{
            'kind': 'override',
            'key': '05-01/check',
            'reason': 'r',
          },
        ),
        (
          2,
          <String, Object?>{
            'kind': 'ruling',
            'step': '05-01',
            'verdict': 'test_wrong',
          },
        ),
        (
          3,
          <String, Object?>{
            'kind': 'ruling',
            'step': '05-02',
            'verdict': 'test_right',
          },
        ),
      ]);
      final String note = _noteOf(
        ledger,
        review: <String, ReviewTally>{
          'spec': const ReviewTally(
            raised: 3,
            refuted: 1,
            fixed: 2,
            deferred: 0,
          ),
          'quality': const ReviewTally(
            raised: 2,
            refuted: 0,
            fixed: 1,
            deferred: 1,
          ),
        },
      );
      final Map<Object?, Object?> fm = _frontmatter(note);
      expect(fm['deferred_findings'], 1);
      expect(fm['overrides'], 1);
      expect(note, contains('| spec | 3 | 1 | 2 | 0 |'));
      expect(note, contains('| quality | 2 | 0 | 1 | 1 |'));
      expect(note, contains('| 05-01 | test_wrong |'));
      expect(note, contains('| 05-02 | test_right |'));
    });

    test('keeps every existing frontmatter key', () {
      final Map<Object?, Object?> fm = _frontmatter(
        _noteOf(
          _ledgerOf(dir, <(num, Map<String, Object?>)>[
            (0, _launch('a/red', 'x')),
          ]),
        ),
      );
      expect(
        fm.keys,
        // lint-allow: smriti/unordered-matchers — the frontmatter is a parsed map and the test asserts only that each key is kept, not the key order
        containsAll(<dynamic>[
          'tags',
          'topic',
          'chain',
          'finished',
          'cost_usd',
          'tokens_m',
          'agent_runs',
          'opus_cost_usd',
          'review_cost_usd',
          'gate_failures',
          'halts',
          'max_rung',
        ]),
      );
    });
  });

  test('a halt with no unit of work still names a note', () {
    final Map<String, String> notes = failureNotes(
      topic: 't',
      chain: '05',
      finished: DateTime.utc(2026, 9, 30),
      failures: _failuresIn(
        <Map<String, Object?>>[
          <String, Object?>{'kind': 'halt', 'where': '', 'reason': 'a'},
          <String, Object?>{'kind': 'halt', 'where': '', 'reason': 'b'},
        ],
        topic: 't',
        chain: '05',
      ),
    );
    expect(notes.keys, <String>['halt-1.md', 'halt-2.md']);
  });

  group('the halt report appendix', () {
    test('collapses the launches and gates tables in a details block', () {
      final Directory dir = Directory.systemTemp.createTempSync('run_notes_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final Ledger ledger = _ledgerOf(dir, <(num, Map<String, Object?>)>[
        (0, _launch('05-01/red', 'test-writer')),
        (1, _gateRun('red t 05-01', 30)),
      ]);
      final String text = haltTelemetry(ledger.rows());
      expect(text, startsWith('<details>'));
      expect(text, endsWith('</details>'));
      expect(text, contains('| 05-01/red | test-writer |'));
      expect(text, contains('| red | 1 | 0 |'));
    });
  });

  group('the probe in the run notes (#904)', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('run_notes_'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('lists the prober launch with role prober and counts it as an agent '
        'run', () {
      final Ledger ledger = _ledgerOf(dir, <(num, Map<String, Object?>)>[
        (0, _launch('05-01/red', 'test-writer')),
        (1, _launch('05-01/probe', 'prober')),
      ]);
      final String note = _noteOf(ledger);
      expect(
        note,
        contains(
          '| 05-01/probe | prober | sonnet high | 1 | 1 | success | 4 | 115 | 5.0k | 1.0 |',
        ),
      );
      expect(_frontmatter(note)['agent_runs'], 2);
      expect(
        haltTelemetry(ledger.rows()),
        contains('| 05-01/probe | prober |'),
      );
    });

    test('tabulates the probe gate under its gate name, failures included', () {
      final Ledger ledger = _ledgerOf(dir, <(num, Map<String, Object?>)>[
        (
          0,
          <String, Object?>{
            ..._gateRun('probe', 30, ok: false),
            'key': '05-01/probe',
          },
        ),
      ]);
      final String note = _noteOf(ledger);
      expect(note, contains('| probe | 1 | 1 | 0.5 | 0.5 |'));
    });

    test('the cost report lists the prober role with its tokens and cost', () {
      final Ledger ledger = _ledgerOf(dir, <(num, Map<String, Object?>)>[
        (0, _launch('05-01/red', 'test-writer')),
        (1, _launch('05-01/probe', 'prober')),
      ]);
      final String report = costReport(
        Templates(
          Workspace('/w', const IoShell(), files: MemoryFileStore()),
          read: (String _) => '{{rows}}\n{{by_role}}',
        ),
        ledger,
        _kT0,
        _kT0.add(const Duration(hours: 5)),
      );
      expect(report, contains('| 05-01 | probe | prober | 1 |'));
      expect(report, contains(r'test-writer 0.1k ($0.10)'));
      expect(report, contains(r'prober 0.1k ($0.10)'));
    });
  });
}
