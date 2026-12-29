@Timeout(Duration(minutes: 3))
library;

import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import 'support/agentctl_binary.dart';

final AgentctlBinary _kBin = AgentctlBinary();

void main() {
  setUpAll(() async {
    final ProcessResult compile = await _kBin.compile('agentctl_entry_');
    expect(compile.exitCode, 0, reason: '${compile.stderr}');
  });

  tearDownAll(_kBin.dispose);

  test(
    'a topic command with no topic is a JSON error naming the gate (A3)',
    () async {
      final ProcessResult r = await _kBin.run(<String>['feature-run']);
      expect(r.exitCode, 2);
      final Map<String, Object?> json = jsonDecode(
        (r.stdout as String).trim().split('\n').last,
      ) as Map<String, Object?>;
      expect(json.keys.toList(), <String>['gate', 'ok', 'error']);
      expect(json['gate'], 'feature-run');
      expect(json['ok'], false);
      expect(
        (json['error']! as String).split('\n').first,
        'feature-run: missing <topic>',
      );
    },
  );
}
