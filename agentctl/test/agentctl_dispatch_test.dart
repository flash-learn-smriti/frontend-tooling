@Timeout(Duration(minutes: 3))
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'support/agentctl_binary.dart';

const List<String> _kCommands = <String>[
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
  'check',
  'chain-gate',
  'chain-lint',
  'remote-tests',
  'platform-builds',
  'route-walk',
  'quick',
  'new-spec',
  'plan-check',
  'red',
  'green',
  'precheck',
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

final AgentctlBinary _kBin = AgentctlBinary();

Future<ProcessResult> _run(List<String> args) => _kBin.run(args);

Map<String, Object?> _error(ProcessResult r) {
  expect(r.exitCode, 2);
  final List<String> lines = (r.stdout as String).trim().split('\n');
  final Map<String, Object?> json =
      jsonDecode(lines.last) as Map<String, Object?>;
  expect(json.keys.toList(), <String>['gate', 'ok', 'error']);
  expect(json['ok'], false);
  return json;
}

String _firstLine(Map<String, Object?> json) =>
    (json['error']! as String).split('\n').first;

void main() {
  setUpAll(() async {
    final ProcessResult compile = await _kBin.compile('agentctl_dispatch_');
    expect(compile.exitCode, 0, reason: '${compile.stderr}');
    expect(Directory(p.join(_kBin.checkout.path, '.git')).existsSync(), isTrue);
  });

  tearDownAll(_kBin.dispose);

  test('no arguments print the usage on stdout and exit 2 (A2)', () async {
    final ProcessResult r = await _run(<String>[]);
    expect(r.exitCode, 2);
    expect(r.stdout as String, contains('agentctl <command>'));
  });

  test('--help prints a usage naming every command and exits 0 (A2)', () async {
    final ProcessResult r = await _run(<String>['--help']);
    expect(r.exitCode, 0);
    final String out = r.stdout as String;
    for (final String name in _kCommands) {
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

  test('dev-env and env-check are unknown commands (A3)', () async {
    for (final String name in <String>['dev-env', 'env-check']) {
      final Map<String, Object?> json = _error(await _run(<String>[name]));
      expect(json['gate'], name);
      expect(_firstLine(json), 'unknown command "$name"');
    }
  });

  test(
    'an unknown command prints one JSON error line and exits 2 (A3)',
    () async {
      final Map<String, Object?> json = _error(await _run(<String>['nope']));
      expect(json['gate'], 'nope');
      expect(_firstLine(json), 'unknown command "nope"');
    },
  );

  test(
    'a missing positional is a JSON error naming it and exits 2 (A3)',
    () async {
      final Map<String, Object?> json = _error(
        await _run(<String>['plan-check']),
      );
      expect(json['gate'], 'plan-check');
      expect(_firstLine(json), 'plan-check: missing <topic>');
    },
  );

  test(
    'a missing valued flag is a JSON error naming it and exits 2 (A3)',
    () async {
      final Map<String, Object?> json = _error(
        await _run(<String>['quick', 't']),
      );
      expect(json['gate'], 'quick');
      expect(_firstLine(json), 'quick: missing --since=<value>');
    },
  );

  test('status of a topic with no run is a JSON error and exits 2 (A3)', () async {
    final Map<String, Object?> json = _error(
      await _run(<String>['status', 'nosuch']),
    );
    expect(json['gate'], 'status');
    expect(
      _firstLine(json),
      'no run has written a status yet: '
      '${p.join(_kBin.tmp.path, 'state', 'agentctl', 'nosuch', 'status.json')}',
    );
  });
}
