@Timeout(Duration(minutes: 3))
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'support/agentctl_binary.dart';

final _bin = AgentctlBinary();

Future<ProcessResult> _run(List<String> args) => _bin.run(args);

/// The decoded stdout of a run, after checking it is exactly one line.
Map<String, Object?> _line(ProcessResult r) {
  final lines = (r.stdout as String)
      .split('\n')
      .where((l) => l.trim().isNotEmpty)
      .toList();
  expect(lines, hasLength(1));
  return jsonDecode(lines.single) as Map<String, Object?>;
}

void main() {
  setUpAll(() async {
    final compile = await _bin.compile('agentctl_gate_output_');
    expect(compile.exitCode, 0, reason: '${compile.stderr}');
  });

  setUp(() async {
    expect((await _bin.resetCheckout()).exitCode, 0);
  });

  tearDownAll(_bin.dispose);

  test('a passing gate prints one JSON line with gate, ok and summary first and exits 0 (A4)', () async {
    final r = await _run(['motion-check']);
    expect(r.exitCode, 0);
    final json = _line(r);
    expect(json.keys.toList(), ['gate', 'ok', 'summary', 'files']);
    expect(json['gate'], 'motion-check');
    expect(json['ok'], true);
    expect(json['files'], isEmpty);
  });

  test('a gate on a topic without a spec writes no report and prints no report key (A4)', () async {
    final json = _line(await _run(['motion-check']));
    expect(json, isNot(contains('report')));
    expect(
      Directory(p.join(_bin.checkout.path, '.agent')).existsSync(),
      isFalse,
    );
  });

  test(
    'a failing gate prints one JSON line with its report path and exits 1 (A4)',
    () async {
      Directory(p.join(_bin.checkout.path, 'docs', 'specs', 'demo'))
          .createSync(recursive: true);
      final r = await _run(['plan-check', 'demo']);
      expect(r.exitCode, 1);
      final json = _line(r);
      expect(json.keys.toList(), ['gate', 'ok', 'summary', 'report', 'issues']);
      expect(json['ok'], false);
      expect(json['report'], '.agent/runs/demo/plan-check.json');
    },
  );

  test('the report file holds the printed JSON without report, plus details, indented by two spaces (A4)', () async {
    Directory(p.join(_bin.checkout.path, 'docs', 'specs', 'demo'))
        .createSync(recursive: true);
    final printed = _line(await _run(['plan-check', 'demo']));
    final file = File(
      p.join(_bin.checkout.path, '.agent', 'runs', 'demo', 'plan-check.json'),
    );
    expect(file.existsSync(), isTrue);
    final text = file.readAsStringSync();
    final decoded = jsonDecode(text) as Map<String, Object?>;
    expect(decoded.keys.toList(), [
      'gate',
      'ok',
      'summary',
      'issues',
      'details',
    ]);
    expect(
      {
        for (final e in decoded.entries)
          if (e.key != 'details') e.key: e.value,
      },
      {
        for (final e in printed.entries)
          if (e.key != 'report') e.key: e.value,
      },
    );
    expect(text, const JsonEncoder.withIndent('  ').convert(decoded));
  });

  test(
    'plan-check of a missing spec is a JSON error and exits 2 (A3)',
    () async {
      final r = await _run(['plan-check', 'nosuch']);
      expect(r.exitCode, 2);
      final json = _line(r);
      expect(json.keys.toList(), ['gate', 'ok', 'error']);
      expect(
        (json['error']! as String).split('\n').first,
        'no such spec: docs/specs/nosuch',
      );
    },
  );
}
