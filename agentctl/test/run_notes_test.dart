import 'dart:io';

import 'package:agentctl/src/orchestrator/ledger.dart';
import 'package:agentctl/src/orchestrator/run_notes.dart';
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

void main() {
  group('failuresIn', () {
    test('groups failed gates by gate and unit, keeping the first cause', () {
      final f = failuresIn(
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
      final f = failuresIn(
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
      final f = failuresIn(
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
      final f = failuresIn(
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
    final ledger = Ledger(p.join(dir.path, 'chain-05.jsonl'));
    void agent(String key, String model, double cost) => ledger.append({
      'kind': 'agent',
      'key': key,
      'model': model,
      'cost_usd': cost,
      'usage': const Usage(input: 1000000, output: 250000).toJson(),
    });
    agent('05-01/red', 'sonnet', 0.5);
    agent('05-01/red/diagnosis', 'opus', 1.25);
    agent('review/spec/05-01', 'sonnet', 0.25);
    ledger
      ..append({'kind': 'pass', 'key': '05-01/red', 'rung': 5})
      ..append(_gate('red t 05-01'));
    final failures = failuresIn(ledger.read(), topic: 't', chain: '05');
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
      'agent_runs': 3,
      'opus_cost_usd': 1.25,
      'review_cost_usd': 0.25,
      'gate_failures': 1,
      'halts': 0,
      'max_rung': 5,
    });
    expect(note, contains('| cost table |'));
    expect(note, contains('| gate | 05-01 | red | 1 | red t 05-01 ✘ |  |'));
  });

  test('each failure gets a note named after where it happened', () {
    final notes = failureNotes(
      topic: 't',
      chain: '05',
      finished: DateTime.utc(2026, 9, 30),
      failures: failuresIn(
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
}
