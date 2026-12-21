@Timeout(Duration(minutes: 3))
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'support/agentctl_binary.dart';

final AgentctlBinary _kBin = AgentctlBinary();

Future<ProcessResult> _run(List<String> args) => _kBin.run(args);

Map<String, Object?> _line(ProcessResult r) {
  final List<String> lines = (r.stdout as String)
      .split('\n')
      .where((String l) => l.trim().isNotEmpty)
      .toList();
  expect(lines, hasLength(1));
  return jsonDecode(lines.single) as Map<String, Object?>;
}

void main() {
  setUpAll(() async {
    final ProcessResult compile = await _kBin.compile('agentctl_gate_output_');
    expect(compile.exitCode, 0, reason: '${compile.stderr}');
  });

  setUp(() async {
    expect((await _kBin.resetCheckout()).exitCode, 0);
  });

  tearDownAll(_kBin.dispose);

  test('a passing gate prints one JSON line with gate, ok and summary first and exits 0 (A4)', () async {
    final ProcessResult r = await _run(<String>['motion-check']);
    expect(r.exitCode, 0);
    final Map<String, Object?> json = _line(r);
    expect(json.keys.toList(), <String>['gate', 'ok', 'summary', 'files']);
    expect(json['gate'], 'motion-check');
    expect(json['ok'], true);
    expect(json['files'], isEmpty);
  });

  test('a gate on a topic without a spec writes no report and prints no report key (A4)', () async {
    final Map<String, Object?> json = _line(
      await _run(<String>['motion-check']),
    );
    expect(json, isNot(contains('report')));
    expect(
      Directory(p.join(_kBin.checkout.path, '.agent')).existsSync(),
      isFalse,
    );
  });

  test(
    'a failing gate prints one JSON line with its report path and exits 1 (A4)',
    () async {
      Directory(p.join(_kBin.checkout.path, 'docs', 'specs', 'demo'))
          .createSync(recursive: true);
      final ProcessResult r = await _run(<String>['plan-check', 'demo']);
      expect(r.exitCode, 1);
      final Map<String, Object?> json = _line(r);
      expect(json.keys.toList(), <String>[
        'gate',
        'ok',
        'summary',
        'report',
        'issues',
      ]);
      expect(json['ok'], false);
      expect(json['report'], '.agent/runs/demo/plan-check.json');
    },
  );

  test('the report file holds the printed JSON without report, plus details, indented by two spaces (A4)', () async {
    Directory(p.join(_kBin.checkout.path, 'docs', 'specs', 'demo'))
        .createSync(recursive: true);
    final Map<String, Object?> printed = _line(
      await _run(<String>['plan-check', 'demo']),
    );
    final File file = File(
      p.join(_kBin.checkout.path, '.agent', 'runs', 'demo', 'plan-check.json'),
    );
    expect(file.existsSync(), isTrue);
    final String text = file.readAsStringSync();
    final Map<String, Object?> decoded =
        jsonDecode(text) as Map<String, Object?>;
    expect(decoded.keys.toList(), <String>[
      'gate',
      'ok',
      'summary',
      'issues',
      'details',
    ]);
    expect(
      <String, Object?>{
        for (final MapEntry<String, Object?> e in decoded.entries)
          if (e.key != 'details') e.key: e.value,
      },
      <String, Object?>{
        for (final MapEntry<String, Object?> e in printed.entries)
          if (e.key != 'report') e.key: e.value,
      },
    );
    expect(text, const JsonEncoder.withIndent('  ').convert(decoded));
  });

  test(
    'plan-check of a missing spec is a JSON error and exits 2 (A3)',
    () async {
      final ProcessResult r = await _run(<String>['plan-check', 'nosuch']);
      expect(r.exitCode, 2);
      final Map<String, Object?> json = _line(r);
      expect(json.keys.toList(), <String>['gate', 'ok', 'error']);
      expect(
        (json['error']! as String).split('\n').first,
        'no such spec: docs/specs/nosuch',
      );
    },
  );
}
