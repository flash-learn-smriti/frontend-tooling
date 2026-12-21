import 'dart:convert';

import 'package:agentctl/src/core/cli/report_file.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:test/test.dart';

void main() {
  GateResult result({Map<String, Object?>? details}) => GateResult(
    'g',
    ok: true,
    summary: 's',
    data: <String, Object?>{'b': 1, 'a': 2},
    details: details,
  );

  test('toJson puts gate, ok, summary and report first, then data in '
      'insertion order (A6)', () {
    expect(
      jsonEncode(result().toJson(report: 'r')),
      '{"gate":"g","ok":true,"summary":"s","report":"r","b":1,"a":2}',
    );
  });

  test('toJson without a report has no report key and never includes '
      'details (A6)', () {
    expect(result().toJson().keys.toList(), <String>[
      'gate',
      'ok',
      'summary',
      'b',
      'a',
    ]);
    expect(
      result(details: <String, Object?>{'d': 1})
          .toJson()
          .containsKey('details'),
      isFalse,
    );
    expect(
      result(details: <String, Object?>{'d': 1})
          .toJson(report: 'r')
          .containsKey('details'),
      isFalse,
    );
  });

  test('a result built without data or details has empty maps (A6)', () {
    final GateResult r = GateResult('g', ok: false, summary: 's');
    expect(r.data, <String, Object?>{});
    expect(r.details, <String, Object?>{});
  });

  test('writeReport writes toJson plus details with a two-space indent and '
      'returns the relative path (A6)', () {
    final MemoryFileStore store = MemoryFileStore();
    final String rel = writeReport(
      '/root',
      'topic',
      'name',
      result(details: <String, Object?>{'d': 1}),
      files: store,
    );
    expect(rel, '.agent/runs/topic/name.json');
    expect(
      store.read('/root/.agent/runs/topic/name.json').toNullable(),
      '{\n'
      '  "gate": "g",\n'
      '  "ok": true,\n'
      '  "summary": "s",\n'
      '  "b": 1,\n'
      '  "a": 2,\n'
      '  "details": {\n'
      '    "d": 1\n'
      '  }\n'
      '}',
    );
  });
}
