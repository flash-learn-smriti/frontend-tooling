@Timeout(Duration(minutes: 3))
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'support/agentctl_binary.dart';

const _commands = [
  'sandbox-settings',
  'probe-context',
  'status',
  'run-chain',
  'feature-run',
  'restack',
  'gh-sync',
  'publish-milestone',
  'feature-start',
  'publish-plan',
  'rollback',
  'feature-finish',
  'estimates',
  'env-check',
  'dev-env',
  'check',
  'chain-gate',
  'quick',
  'new-spec',
  'plan-check',
  'red',
  'green',
  'snap',
  'bench',
  'polish',
  't',
  'gen',
  'deps',
  'step-deps',
  'docs-check',
  'motion-check',
  'progress',
];

final _bin = AgentctlBinary();

Future<ProcessResult> _run(List<String> args) => _bin.run(args);

/// The decoded last stdout line of an error run, after checking its shape.
Map<String, Object?> _error(ProcessResult r) {
  expect(r.exitCode, 2);
  final lines = (r.stdout as String).trim().split('\n');
  final json = jsonDecode(lines.last) as Map<String, Object?>;
  expect(json.keys.toList(), ['gate', 'ok', 'error']);
  expect(json['ok'], false);
  return json;
}

String _firstLine(Map<String, Object?> json) =>
    (json['error']! as String).split('\n').first;

void main() {
  setUpAll(() async {
    final compile = await _bin.compile('agentctl_dispatch_');
    expect(compile.exitCode, 0, reason: '${compile.stderr}');
    expect(Directory(p.join(_bin.checkout.path, '.git')).existsSync(), isTrue);
  });

  tearDownAll(_bin.dispose);

  test('no arguments print the usage on stdout and exit 2 (A2)', () async {
    final r = await _run([]);
    expect(r.exitCode, 2);
    expect(r.stdout as String, contains('agentctl <command>'));
  });

  test('--help prints a usage naming every command and exits 0 (A2)', () async {
    final r = await _run(['--help']);
    expect(r.exitCode, 0);
    final out = r.stdout as String;
    for (final name in _commands) {
      expect(
        RegExp(
          '^\\s*${RegExp.escape(name)}(\\s|\$)',
          multiLine: true,
        ).hasMatch(out),
        isTrue,
        reason: name,
      );
    }
  });

  test(
    'an unknown command prints one JSON error line and exits 2 (A3)',
    () async {
      final json = _error(await _run(['nope']));
      expect(json['gate'], 'nope');
      expect(_firstLine(json), 'unknown command "nope"');
    },
  );

  test(
    'a missing positional is a JSON error naming it and exits 2 (A3)',
    () async {
      final json = _error(await _run(['plan-check']));
      expect(json['gate'], 'plan-check');
      expect(_firstLine(json), 'plan-check: missing <topic>');
    },
  );

  test(
    'a missing valued flag is a JSON error naming it and exits 2 (A3)',
    () async {
      final json = _error(await _run(['quick', 't']));
      expect(json['gate'], 'quick');
      expect(_firstLine(json), 'quick: missing --since=<value>');
    },
  );

  test('status of a topic with no run is a JSON error and exits 2 (A3)', () async {
    final json = _error(await _run(['status', 'nosuch']));
    expect(json['gate'], 'status');
    expect(
      _firstLine(json),
      'no run has written a status yet: '
      '${p.join(_bin.tmp.path, 'state', 'agentctl', 'nosuch', 'status.json')}',
    );
  });
}
