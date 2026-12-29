import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/pr_body.dart';
import 'package:agentctl/src/reporting/domain/run_notes.dart';
import 'package:agentctl/src/reporting/domain/run_stats.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/io_shell.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/templates.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import '../../support/host_docs.dart';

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
  finished: _kT0.add(const Duration(hours: 5)),
  ledger: ledger,
  report: ChainRunReport(
    costTable: '| cost table |',
    failures: failuresIn(ledger.rows(), topic: 't', chain: '05'),
    review: review,
  ),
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

Map<String, Object?> _verdict(
  String id,
  String rule, {
  String stage = 'quality',
  bool refuted = false,
  String category = 'tests',
  String title = 'T',
  String file = 'a.dart',
}) => <String, Object?>{
  'kind': 'verdict',
  'stage': stage,
  'id': id,
  'refuted': refuted,
  'source': 'B1',
  'category': category,
  'title': title,
  'file': file,
  'rule': rule,
};

Ledger _findingsLedger(Directory dir) =>
    _ledgerOf(dir, <(num, Map<String, Object?>)>[
      (0, _verdict('S1', 'judgment', stage: 'spec', title: 'Title one')),
      (
        1,
        _verdict(
          'Q1',
          'judgment',
          category: 'correctness',
          title: 'Title two',
          file: 'b.dart',
        ),
      ),
      (
        2,
        _verdict(
          'Q2',
          'smriti/clock',
          category: 'clock',
          title: 'Wall clock',
          file: 'c.dart',
        ),
      ),
      (
        3,
        _verdict(
          'Q3',
          'smriti/not-yet-a-rule',
          category: 'naming',
          title: 'Proposed rule',
          file: 'd.dart',
        ),
      ),
      (
        4,
        _verdict(
          'Q4',
          'judgment',
          refuted: true,
          title: 'Refuted one',
          file: 'e.dart',
        ),
      ),
    ]);

VerdictRow _row(
  String id,
  String rule, {
  String category = 'tests',
  String title = 'T',
  String file = 'a.dart',
}) => VerdictRow(
  stage: 'quality',
  id: id,
  refuted: false,
  source: 'B1',
  category: category,
  title: title,
  file: file,
  rule: rule,
);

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
        finished: _kT0.add(const Duration(hours: 5)),
        ledger: ledger,
        report: const ChainRunReport(
          costTable: '| cost table |',
          failures: <RunFailure>[],
        ),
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

    test('places a failed keyless gate naming several units at its last '
        'unit', () {
      final List<RunFailure> f = _failuresIn(
        <Map<String, Object?>>[
          _gate('check t 05-02 05-03'),
          _gate('check t 05-02 chain'),
        ],
        topic: 't',
        chain: '05',
      );
      expect(
        <String>[for (final RunFailure x in f) '${x.gate}@${x.where}'],
        <String>['check@05-03', 'check@chain'],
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

    test('the Failures table shows the rule ids and file:line the summary '
        'names', () {
      final Directory dir = Directory.systemTemp.createTempSync('rn_rules_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final Ledger ledger = _ledgerOf(dir, <(num, Map<String, Object?>)>[
        (
          0,
          _gate(
            'polish t 05-02',
            summary:
                '2 custom lint violation(s): smriti/test-mirror '
                'packages/x/test/a_test.dart:12, smriti/clock '
                'packages/x/lib/b.dart:3',
          ),
        ),
      ]);
      final String note = _noteOf(ledger);
      final String failures = note.substring(note.indexOf('## Failures'));
      expect(failures, contains('smriti/test-mirror'));
      expect(failures, contains('packages/x/test/a_test.dart:12'));
      expect(failures, contains('smriti/clock'));
    });

    test('a repeat of the first cause clears the last cause', () {
      final List<RunFailure> f = _failuresIn(
        <Map<String, Object?>>[
          _gate('check t 05-02', summary: 'A'),
          _gate('check t 05-02', summary: 'B'),
          _gate('check t 05-02', summary: 'A'),
        ],
        topic: 't',
        chain: '05',
      );
      expect(f, hasLength(1));
      expect(f.single.count, 3);
      expect(f.single.cause, 'A');
      expect(f.single.lastCause, '');
    });

    test('rows that are neither a failed gate nor a halt are ignored', () {
      expect(
        _failuresIn(
          <Map<String, Object?>>[
            <String, Object?>{'kind': 'sleep', 'seconds': 5},
            _gate('check t 05-01', ok: true),
          ],
          topic: 't',
          chain: '05',
        ),
        isEmpty,
      );
    });

    test(
      'one gate on two units gives one row per unit, in first-seen order',
      () {
        final List<RunFailure> f = _failuresIn(
          <Map<String, Object?>>[
            _gate('check t 05-02'),
            _gate('check t 05-01'),
            _gate('check t 05-02'),
          ],
          topic: 't',
          chain: '05',
        );
        expect(
          <String>[
            for (final RunFailure x in f) '${x.gate}@${x.where} ×${x.count}',
          ],
          <String>['check@05-02 ×2', 'check@05-01 ×1'],
        );
      },
    );

    test('a key that is not a unit of work is the place itself', () {
      final List<RunFailure> f = _failuresIn(
        <Map<String, Object?>>[
          <String, Object?>{..._gate('check t 05-02'), 'key': 'lint'},
        ],
        topic: 't',
        chain: '05',
      );
      expect(
        <String>[for (final RunFailure x in f) '${x.gate}@${x.where}'],
        <String>['check@lint'],
      );
    });
  });

  test('the chain note links the gate failure summary when given its path', () {
    final Directory dir = Directory.systemTemp.createTempSync('rn_link_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final Ledger ledger = _ledgerOf(dir, <(num, Map<String, Object?>)>[]);
    String noteWith(String? path) => chainRunNote(
      topic: 't',
      chain: '05',
      finished: DateTime.utc(2026, 10, 4, 12),
      ledger: ledger,
      report: ChainRunReport(
        costTable: '| cost table |',
        failures: const <RunFailure>[],
        gateFailuresPath: path,
      ),
    );
    expect(
      noteWith(gateFailuresPath('docs/specs/t')),
      contains('docs/specs/t/runs/gate-failures.md'),
    );
    expect(noteWith(null), isNot(contains('gate-failures')));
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
      report: ChainRunReport(costTable: '| cost table |', failures: failures),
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
      'findings_confirmed': 0,
      'findings_judgment': 0,
      'findings_rule_tagged': 0,
      'findings_rule_bugs': 0,
      'amendments': 0,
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

  test('a failure with no place and no gate is named by its position', () {
    final Map<String, String> notes = failureNotes(
      topic: 't',
      chain: '05',
      finished: DateTime.utc(2026, 9, 30),
      failures: <RunFailure>[
        RunFailure(kind: 'gate', where: '', gate: '', cause: 'boom'),
        RunFailure(kind: 'gate', where: '', gate: '', cause: 'bang'),
      ],
    );
    expect(notes.keys, <String>['failure-1.md', 'failure-2.md']);
    final Map<Object?, Object?> fm = _frontmatter(notes['failure-1.md']!);
    expect(fm.containsKey('gate'), isFalse);
    expect(fm['kind'], 'gate');
    expect(fm['cause'], 'boom');
  });

  test('a third failure in the same place takes the next free name', () {
    final Map<String, String> notes = failureNotes(
      topic: 't',
      chain: '05',
      finished: DateTime.utc(2026, 9, 30),
      failures: _failuresIn(
        <Map<String, Object?>>[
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
          <String, Object?>{
            'kind': 'halt',
            'where': '05-02/check',
            'reason': 'c',
          },
        ],
        topic: 't',
        chain: '05',
      ),
    );
    expect(notes.keys, <String>[
      'halt-05-02-check.md',
      'halt-05-02-check-2.md',
      'halt-05-02-check-3.md',
    ]);
    expect(
      notes['halt-05-02-check-3.md'],
      contains('# Chain 05 halted at 05-02/check'),
    );
  });

  test('a gate note carries its last cause, its count and the chain link', () {
    final Map<String, String> notes = failureNotes(
      topic: 't',
      chain: '05',
      finished: DateTime.utc(2026, 9, 30),
      failures: _failuresIn(
        <Map<String, Object?>>[
          _gate('check t 05-02', summary: 'A'),
          _gate('check t 05-02', summary: 'B'),
        ],
        topic: 't',
        chain: '05',
      ),
    );
    expect(notes.keys, <String>['05-02-check.md']);
    final String note = notes['05-02-check.md']!;
    expect(_frontmatter(note), <String, Object>{
      'tags': <String>['run-failure'],
      'topic': 't',
      'chain': '05',
      'finished': '2026-09-30',
      'kind': 'gate',
      'where': '05-02',
      'gate': 'check',
      'failures': 2,
      'cause': 'A',
      'last_cause': 'B',
    });
    expect(note, contains('# check failed at 05-02 in chain 05'));
    expect(note, contains('[[specs/t/runs/chain-05|Chain 05 run]]'));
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

  group('findings by rule (#920)', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('run_notes_'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('frontmatter counts findings by confirmation and rule', () {
      final Map<Object?, Object?> fm = _frontmatter(
        _noteOf(_findingsLedger(dir)),
      );
      expect(fm['findings_confirmed'], 4);
      expect(fm['findings_judgment'], 2);
      expect(fm['findings_rule_tagged'], 2);
      expect(fm['findings_rule_bugs'], 1);
    });

    test('the findings table groups confirmed findings by rule, judgment '
        'first, and leaves out refuted ones', () {
      final String note = _noteOf(_findingsLedger(dir));
      expect(
        note,
        contains(
          '| judgment | 2 | S1 tests: Title one (a.dart); Q1 correctness: Title two (b.dart) |',
        ),
      );
      expect(
        note,
        contains('| smriti/clock | 1 | Q2 clock: Wall clock (c.dart) |'),
      );
      expect(
        note,
        contains(
          '| smriti/not-yet-a-rule | 1 | Q3 naming: Proposed rule (d.dart) |',
        ),
      );
      final int judgment = note.indexOf('| judgment | 2 |');
      expect(judgment, lessThan(note.indexOf('| smriti/clock | 1 |')));
      expect(judgment, lessThan(note.indexOf('| smriti/not-yet-a-rule | 1 |')));
      expect(note, isNot(contains('Refuted one')));
      expect(note, isNot(contains('e.dart')));
    });

    test('the rule bugs table lists only findings with a shipped rule', () {
      final String note = _noteOf(_findingsLedger(dir));
      final int bugs = note.indexOf('## Rule bugs');
      final int disputes = note.indexOf('## Disputes');
      final String section = note.substring(bugs, disputes);
      expect(section, contains('| smriti/clock | Q2 | c.dart | Wall clock |'));
      expect(section, isNot(contains('smriti/not-yet-a-rule')));
    });

    test('the findings sections sit between review and disputes', () {
      final String note = _noteOf(_findingsLedger(dir));
      final int review = note.indexOf('## Review');
      final int byRule = note.indexOf('## Findings by rule');
      final int bugs = note.indexOf('## Rule bugs');
      final int disputes = note.indexOf('## Disputes');
      expect(review, isNonNegative);
      expect(byRule, greaterThan(review));
      expect(bugs, greaterThan(byRule));
      expect(disputes, greaterThan(bugs));
      expect(
        note,
        contains(
          'Across features: [[costs.base]], [[failures.base]] and [[findings.base]].',
        ),
      );
    });

    test('a repeated stage and id counts by its last record', () {
      final Ledger ledger = _ledgerOf(dir, <(num, Map<String, Object?>)>[
        (0, _verdict('Q1', 'judgment', title: 'Duplicate title')),
        (
          1,
          _verdict('Q1', 'judgment', refuted: true, title: 'Duplicate title'),
        ),
      ]);
      final String note = _noteOf(ledger);
      expect(_frontmatter(note)['findings_confirmed'], 0);
      expect(note, contains('_No confirmed finding._'));
      expect(note, isNot(contains('Duplicate title')));
    });

    test('an old verdict row without rule metadata lists under (none)', () {
      final Ledger ledger = _ledgerOf(dir, <(num, Map<String, Object?>)>[
        (
          0,
          <String, Object?>{
            'kind': 'verdict',
            'stage': 'quality',
            'id': 'Q1',
            'refuted': false,
            'source': 'B1',
          },
        ),
      ]);
      final String note = _noteOf(ledger);
      final Map<Object?, Object?> fm = _frontmatter(note);
      expect(fm['findings_confirmed'], 1);
      expect(fm['findings_judgment'], 0);
      expect(fm['findings_rule_tagged'], 0);
      expect(fm['findings_rule_bugs'], 0);
      expect(note, contains('| (none) | 1 |'));
      expect(note, contains('_No confirmed finding names a shipped rule._'));
    });

    test('a chain without verdict rows shows the empty lines', () {
      final Ledger ledger = _ledgerOf(dir, <(num, Map<String, Object?>)>[
        (0, <String, Object?>{'kind': 'run_start'}),
      ]);
      final String note = _noteOf(ledger);
      final Map<Object?, Object?> fm = _frontmatter(note);
      expect(fm['findings_confirmed'], 0);
      expect(fm['findings_judgment'], 0);
      expect(fm['findings_rule_tagged'], 0);
      expect(fm['findings_rule_bugs'], 0);
      expect(note, contains('_No confirmed finding._'));
      expect(note, contains('_No confirmed finding names a shipped rule._'));
    });

    test('the findings table renders the empty and the grouped cases', () {
      expect(
        findingsByRuleTable(const <VerdictRow>[]),
        '_No confirmed finding._',
      );
      expect(
        findingsByRuleTable(<VerdictRow>[_row('Q1', 'judgment', title: 'a|b')]),
        '| Rule | Count | Findings |\n'
        '| --- | ---: | --- |\n'
        r'| judgment | 1 | Q1 tests: a\|b (a.dart) |',
      );
    });

    test('the findings table shows a finding with no rule under (none) and '
        'orders rows by count then label', () {
      expect(
        findingsByRuleTable(<VerdictRow>[
          _row('Q1', 'smriti/clock'),
          _row('Q2', ''),
          _row('Q3', 'smriti/clock'),
        ]).split('\n'),
        <String>[
          '| Rule | Count | Findings |',
          '| --- | ---: | --- |',
          '| smriti/clock | 2 | Q1 tests: T (a.dart); Q3 tests: T (a.dart) |',
          '| (none) | 1 | Q2 tests: T (a.dart) |',
        ],
      );
    });

    test('a rule key with a pipe is escaped in the rule cells', () {
      expect(
        findingsByRuleTable(<VerdictRow>[_row('Q1', 'a|b')]).split('\n').last,
        startsWith(r'| a\|b | 1 |'),
      );
      expect(
        ruleBugsTable(<VerdictRow>[_row('Q1', 'smriti/clock')])
            .split('\n')
            .last,
        startsWith('| smriti/clock | Q1 |'),
      );
    });

    test('the rule bugs table renders the empty and shipped cases', () {
      expect(
        ruleBugsTable(const <VerdictRow>[]),
        '_No confirmed finding names a shipped rule._',
      );
      expect(
        ruleBugsTable(<VerdictRow>[
          _row('Q1', 'judgment'),
          _row('Q2', 'smriti/clock', file: 'c.dart', title: 'a|b'),
          _row('Q3', 'smriti/not-yet-a-rule'),
        ]).split('\n'),
        <String>[
          '| Rule | Finding | File | Title |',
          '| --- | --- | --- | --- |',
          r'| smriti/clock | Q2 | c.dart | a\|b |',
        ],
      );
    });
  });

  group(
    'findings base across chains (#920)',
    skip: hostDoc('docs/bases/findings.base') == null,
    () {
      late Directory dir;
      setUp(() => dir = Directory.systemTemp.createTempSync('findings_base_'));
      tearDown(() => dir.deleteSync(recursive: true));

      YamlMap base() =>
          loadYaml(hostDocText('docs/bases/findings.base')) as YamlMap;

      List<YamlMap> views() =>
          (base()['views'] as YamlList).cast<YamlMap>().toList();

      test('filters to chain run notes in the specs folder', () {
        final YamlMap filters = base()['filters'] as YamlMap;
        expect(filters['and'] as YamlList, <String>[
          'file.inFolder("specs")',
          'file.hasTag("chain-run")',
        ]);
      });

      test('the first view is the last 20 chains, newest first', () {
        final YamlMap view = views().first;
        expect(view['name'], 'Last 20 chains');
        expect(view['limit'], 20);
        final YamlMap firstSort = (view['sort'] as YamlList).first as YamlMap;
        expect(firstSort['property'], 'finished');
        expect(firstSort['direction'], 'DESC');
        expect(view['order'] as YamlList, <String>[
          'topic',
          'chain',
          'finished',
          'findings_confirmed',
          'findings_judgment',
          'findings_rule_tagged',
          'findings_rule_bugs',
        ]);
      });

      test('every findings column in a view is a frontmatter key of a chain '
          'note', () {
        final Map<Object?, Object?> fm = _frontmatter(
          _noteOf(_findingsLedger(dir)),
        );
        final List<String> columns = <String>[
          for (final YamlMap view in views())
            for (final String column
                in (view['order'] as YamlList).cast<String>())
              if (column.startsWith('findings_')) column,
        ];
        expect(columns, isNotEmpty);
        for (final String column in columns) {
          expect(fm.containsKey(column), isTrue, reason: column);
        }
      });
    },
  );

  group('amendments', () {
    String note(List<(num, Map<String, Object?>)> records) {
      final Directory dir = Directory.systemTemp.createTempSync('rn_amend_');
      addTearDown(() => dir.deleteSync(recursive: true));
      return chainRunNote(
        topic: 't',
        chain: '05',
        finished: _kT0.add(const Duration(hours: 5)),
        ledger: _ledgerOf(dir, records),
        report: const ChainRunReport(
          costTable: '| cost table |',
          failures: <RunFailure>[],
        ),
      );
    }

    test('lists each amendment row for review in an Amendments section and '
        'counts them in the frontmatter', () {
      final String n = note(<(num, Map<String, Object?>)>[
        (
          0,
          <String, Object?>{
            'kind': 'amendment',
            'step': '05-02',
            'sha': 'abc12345deadbeef',
            'summary': 'widen files: with b.dart',
          },
        ),
      ]);

      expect(_frontmatter(n)['amendments'], 1);
      final int section = n.indexOf('## Amendments');
      expect(section, isNonNegative);
      expect(section, lessThan(n.indexOf('## Failures')));
      expect(n, contains('05-02'));
      expect(n, contains('abc12345'));
      expect(n, contains('widen files: with b.dart'));
    });

    test('a chain without an amendment row says so and counts zero', () {
      final String n = note(<(num, Map<String, Object?>)>[
        (0, <String, Object?>{'kind': 'run_start'}),
      ]);

      expect(_frontmatter(n)['amendments'], 0);
      expect(n, contains('## Amendments\n\n_No spec was amended._'));
    });
  });

  group('warnings', () {
    String note(List<(num, Map<String, Object?>)> records) {
      final Directory dir = Directory.systemTemp.createTempSync('rn_warn_');
      addTearDown(() => dir.deleteSync(recursive: true));
      return chainRunNote(
        topic: 't',
        chain: '05',
        finished: _kT0.add(const Duration(hours: 5)),
        ledger: _ledgerOf(dir, records),
        report: const ChainRunReport(
          costTable: '| cost table |',
          failures: <RunFailure>[],
        ),
      );
    }

    test('lists each warning row under a Warnings section (G1)', () {
      final String n = note(<(num, Map<String, Object?>)>[
        (
          0,
          <String, Object?>{
            'kind': 'warning',
            'where': '06-01/probe',
            'message': 'prober crashed (crash, 0 turns)',
          },
        ),
      ]);

      final String section = n.substring(n.indexOf('## Warnings'));
      expect(section, contains('06-01/probe'));
      expect(section, contains('prober crashed (crash, 0 turns)'));
    });

    test('says no warnings were raised when the ledger has none (G1)', () {
      final String n = note(<(num, Map<String, Object?>)>[]);

      expect(n, contains('## Warnings'));
    });
  });
}
