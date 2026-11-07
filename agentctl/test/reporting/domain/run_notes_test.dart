import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/reporting/domain/run_notes.dart';
import 'package:agentctl/src/reporting/domain/run_stats.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/data/system_clock.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

Map<String, Object?> _gate(String gate, {bool ok = false, String? summary}) => {
  'kind': 'gate',
  'gate': gate,
  'ok': ok,
  'summary': summary ?? '$gate ✘',
};

Map<Object?, Object?> _frontmatter(String note) =>
    loadYaml(note.split('---\n')[1]) as Map<Object?, Object?>;

final _t0 = DateTime.utc(2026, 10, 4, 8);

/// A ledger holding [records], each stamped [at] minutes after [_t0]; a record
/// without an `at` follows the previous one by a minute.
Ledger _ledgerOf(Directory dir, List<(num, Map<String, Object?>)> records) {
  final path = p.join(dir.path, 'chain-05.jsonl');
  File(path).writeAsStringSync(
    [
      for (final (at, r) in records)
        jsonEncode({
          'ts': _t0.add(Duration(seconds: (at * 60).round())).toIso8601String(),
          ...r,
        }),
    ].map((l) => '$l\n').join(),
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
}) => {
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
  'context': {'first': 1000, 'peak': 5000},
};

Map<String, Object?> _gateRun(String gate, int seconds, {bool ok = true}) => {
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

String _noteOf(Ledger ledger, {Map<String, ReviewTally> review = const {}}) =>
    chainRunNote(
      topic: 't',
      chain: '05',
      finished: DateTime.utc(2026, 10, 4, 12),
      ledger: ledger,
      costTable: '| cost table |',
      failures: failuresIn(ledger.rows(), topic: 't', chain: '05'),
      review: review,
      now: _t0.add(const Duration(hours: 5)),
    );

void main() {
  group('failuresIn', () {
    test('groups failed gates by gate and unit, keeping the first cause', () {
      final f = _failuresIn(
        [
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
        [for (final x in f) '${x.gate}@${x.where} ×${x.count}: ${x.cause}'],
        [
          'check@05-02 ×3: 1 planned case(s) missing',
          'polish --verify@05-01 ×1: 2 analyzer diagnostic(s)',
        ],
      );
      expect(f.first.lastCause, 'changes outside feature_deck');
    });

    test('names a goal by its id and a chain-wide gate "chain"', () {
      final f = _failuresIn(
        [
          _gate('goal t 05 G1 --base=abc'),
          _gate('chain-gate t 05 --base=abc'),
          _gate('bench t'),
        ],
        topic: 't',
        chain: '05',
      );
      expect(
        [for (final x in f) '${x.gate}@${x.where}'],
        ['goal@G1', 'chain-gate@chain', 'bench@chain'],
      );
    });

    test('places a gate by its recorded unit of work', () {
      final f = _failuresIn(
        [
          {
            ..._gate('pin t packages/demo --base=abc'),
            'key': 'review/spec/S1-pin',
          },
          {..._gate('check t 05-02'), 'key': '05-02/check'},
          {..._gate('chain-gate t 05 --base=abc'), 'key': 'chain-gate'},
          {..._gate('goal t 05 G1 --base=abc'), 'key': 'goal/G1'},
        ],
        topic: 't',
        chain: '05',
      );
      expect(
        [for (final x in f) '${x.gate}@${x.where}'],
        [
          'pin@review/spec/S1',
          'check@05-02',
          'chain-gate@chain',
          'goal@goal/G1',
        ],
      );
    });

    test('lists every halt after the gates, with its reason', () {
      final f = _failuresIn(
        [
          {'kind': 'halt', 'where': '05-02/check', 'reason': 'out of scope'},
          _gate('red t 05-01'),
          {'kind': 'halt', 'where': '05-02/check', 'reason': 'out of scope'},
        ],
        topic: 't',
        chain: '05',
      );
      expect(
        [for (final x in f) '${x.kind} ${x.where}'],
        ['gate 05-01', 'halt 05-02/check', 'halt 05-02/check'],
      );
    });
  });

  test('the chain note carries its cost in the frontmatter', () {
    final dir = Directory.systemTemp.createTempSync('run_notes_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final ledger = Ledger(
      p.join(dir.path, 'chain-05.jsonl'),
      files: const IoFileStore(),
      clock: const SystemClock(),
    );
    void agent(String key, String model, double cost) => ledger.record(
      LedgerRow.fromJson({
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
        LedgerRow.fromJson({'kind': 'pass', 'key': '05-01/red', 'rung': 5}),
      )
      ..record(LedgerRow.fromJson(_gate('red t 05-01')));
    final failures = failuresIn(ledger.rows(), topic: 't', chain: '05');
    final note = chainRunNote(
      topic: 't',
      chain: '05',
      finished: DateTime.utc(2026, 9, 30, 12),
      ledger: ledger,
      costTable: '| cost table |',
      failures: failures,
    );
    expect(_frontmatter(note), {
      'tags': ['chain-run'],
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
    });
    expect(note, contains('| cost table |'));
    expect(note, contains('| gate | 05-01 | red | 1 | red t 05-01 ✘ |  |'));
  });

  test('each failure gets a note named after where it happened', () {
    final notes = failureNotes(
      topic: 't',
      chain: '05',
      finished: DateTime.utc(2026, 9, 30),
      failures: _failuresIn(
        [
          _gate('polish t 05-01 --verify', summary: 'says: "x" | y'),
          {'kind': 'halt', 'where': '05-02/check', 'reason': 'a'},
          {'kind': 'halt', 'where': '05-02/check', 'reason': 'b'},
        ],
        topic: 't',
        chain: '05',
      ),
    );
    expect(notes.keys, [
      '05-01-polish-verify.md',
      'halt-05-02-check.md',
      'halt-05-02-check-2.md',
    ]);
    expect(_frontmatter(notes['05-01-polish-verify.md']!), {
      'tags': ['run-failure'],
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

    test('active time is the sum of run spans, halted time the gap between '
        'them, slept time the usage-limit sleeps', () {
      final ledger = _ledgerOf(dir, [
        (0, {'kind': 'run_start'}),
        (10, {'kind': 'sleep', 'seconds': 300}),
        (30, {'kind': 'run_end', 'exit': 1}),
        (90, {'kind': 'run_start'}),
        (120, {'kind': 'run_end', 'exit': 0}),
      ]);
      final t = runTimes(ledger.rows());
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
      final ledger = _ledgerOf(dir, [
        (0, {'kind': 'run_start'}),
        (20, _gateRun('red', 30)),
        (200, {'kind': 'run_start'}),
        (230, {'kind': 'run_end', 'exit': 0}),
      ]);
      final t = runTimes(ledger.rows());
      expect(t.active, const Duration(minutes: 50));
      expect(t.halted, const Duration(minutes: 180));
    });

    test('the run still going ends at now', () {
      final ledger = _ledgerOf(dir, [
        (0, {'kind': 'run_start'}),
        (10, _gateRun('red', 30)),
      ]);
      final t = runTimes(
        ledger.rows(),
        now: _t0.add(const Duration(minutes: 45)),
      );
      expect(t.active, const Duration(minutes: 45));
    });

    test('a ledger from before run records has none', () {
      final ledger = _ledgerOf(dir, [(0, _gateRun('red', 30))]);
      expect(runTimes(ledger.rows()).runs, 0);
    });
  });

  group('the chain note, from the whole ledger', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('run_notes_'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('has one launch row per agent record, two sessions on one rung '
        'included', () {
      final ledger = _ledgerOf(dir, [
        (0, _launch('05-01/red', 'test-writer')),
        (1, _launch('05-01/red', 'test-writer', attempt: 2)),
        (2, _launch('05-01/green', 'implementer', rung: 2, subtype: 'timeout')),
      ]);
      final note = _noteOf(ledger);
      final rows = [
        for (final l in note.split('\n'))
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
      final ledger = _ledgerOf(dir, [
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
      final fm = _frontmatter(_noteOf(ledger));
      expect(fm['tokens'], 407);
      expect(fm['tokens_input'], 11);
      expect(fm['tokens_output'], 22);
      expect(fm['tokens_cache_read'], 330);
      expect(fm['tokens_cache_write'], 44);
      expect(
        (fm['tokens_input'] as int) +
            (fm['tokens_output'] as int) +
            (fm['tokens_cache_read'] as int) +
            (fm['tokens_cache_write'] as int),
        fm['tokens'],
      );
    });

    test('tabulates every gate run, passes included', () {
      final ledger = _ledgerOf(dir, [
        (0, _gateRun('red t 05-01', 30)),
        (1, _gateRun('red t 05-02', 90, ok: false)),
        (2, _gateRun('red t 05-02', 60)),
        (
          3,
          {
            ..._gateRun('chain-gate t 05 --base=x', 600),
            'packages_run': 4,
            'packages_cached': 2,
          },
        ),
      ]);
      final note = _noteOf(ledger);
      expect(note, contains('## Gates'));
      expect(note, contains('| red | 3 | 1 | 3.0 | 1.5 |'));
      expect(note, contains('| chain-gate | 1 | 0 | 10.0 | 10.0 | 4 | 2 |'));
      expect(_frontmatter(note)['gate_minutes'], 13.0);
    });

    test('puts run times in the frontmatter', () {
      final ledger = _ledgerOf(dir, [
        (0, {'kind': 'run_start'}),
        (30, {'kind': 'run_end', 'exit': 1}),
        (90, {'kind': 'run_start'}),
        (120, {'kind': 'run_end', 'exit': 0}),
        (121, {'kind': 'halt', 'where': 'x', 'reason': 'r'}),
      ]);
      final fm = _frontmatter(_noteOf(ledger));
      expect(fm['runs'], 2);
      expect(fm['active_minutes'], 60.0);
      expect(fm['halted_minutes'], 60.0);
      expect(fm['slept_minutes'], 0.0);
      expect(fm['halts'], 1);
    });

    test('max_rung is the highest rung that passed, not the highest tried', () {
      final ledger = _ledgerOf(dir, [
        (0, _launch('05-01/green', 'implementer', rung: 5)),
        (1, {'kind': 'pass', 'key': '05-01/green', 'rung': 3}),
        (2, {'kind': 'pass', 'key': '05-02/red', 'rung': 1}),
      ]);
      expect(_frontmatter(_noteOf(ledger))['max_rung'], 3);
    });

    test('counts deferred findings and overrides, and tabulates the review '
        'and the disputes', () {
      final ledger = _ledgerOf(dir, [
        (
          0,
          {'kind': 'deferred', 'stage': 'quality', 'id': 'B1', 'reason': 'x'},
        ),
        (1, {'kind': 'override', 'key': '05-01/check', 'reason': 'r'}),
        (2, {'kind': 'ruling', 'step': '05-01', 'verdict': 'test_wrong'}),
        (3, {'kind': 'ruling', 'step': '05-02', 'verdict': 'test_right'}),
      ]);
      final note = _noteOf(
        ledger,
        review: {
          'spec': ReviewTally(raised: 3, refuted: 1, fixed: 2, deferred: 0),
          'quality': ReviewTally(raised: 2, refuted: 0, fixed: 1, deferred: 1),
        },
      );
      final fm = _frontmatter(note);
      expect(fm['deferred_findings'], 1);
      expect(fm['overrides'], 1);
      expect(note, contains('| spec | 3 | 1 | 2 | 0 |'));
      expect(note, contains('| quality | 2 | 0 | 1 | 1 |'));
      expect(note, contains('| 05-01 | test_wrong |'));
      expect(note, contains('| 05-02 | test_right |'));
    });

    test('keeps every existing frontmatter key', () {
      final fm = _frontmatter(
        _noteOf(_ledgerOf(dir, [(0, _launch('a/red', 'x'))])),
      );
      expect(
        fm.keys,
        containsAll([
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
    final notes = failureNotes(
      topic: 't',
      chain: '05',
      finished: DateTime.utc(2026, 9, 30),
      failures: _failuresIn(
        [
          {'kind': 'halt', 'where': '', 'reason': 'a'},
          {'kind': 'halt', 'where': '', 'reason': 'b'},
        ],
        topic: 't',
        chain: '05',
      ),
    );
    expect(notes.keys, ['halt-1.md', 'halt-2.md']);
  });

  group('the halt report appendix', () {
    test('collapses the launches and gates tables in a details block', () {
      final dir = Directory.systemTemp.createTempSync('run_notes_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final ledger = _ledgerOf(dir, [
        (0, _launch('05-01/red', 'test-writer')),
        (1, _gateRun('red t 05-01', 30)),
      ]);
      final text = haltTelemetry(ledger.rows());
      expect(text, startsWith('<details>'));
      expect(text, endsWith('</details>'));
      expect(text, contains('| 05-01/red | test-writer |'));
      expect(text, contains('| red | 1 | 0 |'));
    });
  });
}
