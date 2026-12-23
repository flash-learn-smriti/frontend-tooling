import 'dart:io';

import 'package:agentctl/src/workspace/domain/process_group.dart';
import 'package:test/test.dart';

void main() {
  test('Linux wraps the command in setsid --wait', () {
    final GroupedCommand c = groupedCommand('git', <String>[
      'status',
    ], linux: true);
    expect(c.executable, 'setsid');
    expect(c.args, <String>['--wait', 'git', 'status']);
    expect(c.grouped, isTrue);
  });

  test('macOS execs the command from perl after setpgrp', () {
    final GroupedCommand c = groupedCommand(
      'git',
      <String>['status'],
      linux: false,
      macos: true,
    );
    expect(c.executable, '/usr/bin/perl');
    expect(c.args.first, '-e');
    expect(c.args[1], contains('setpgrp(0,0)'));
    expect(c.args.sublist(2), <String>['git', 'status']);
    expect(c.grouped, isTrue);
  });

  test('another platform runs the command unchanged', () {
    final GroupedCommand c = groupedCommand(
      'git',
      <String>['status'],
      linux: false,
      macos: false,
    );
    expect(c.executable, 'git');
    expect(c.args, <String>['status']);
    expect(c.grouped, isFalse);
  });

  test(
    'the macOS wrapper makes the child a group leader and keeps its exit code',
    skip: Platform.isMacOS ? false : 'needs /usr/bin/perl on macOS',
    () async {
      final GroupedCommand c = groupedCommand(
        'zsh',
        <String>['-c', 'exit 7'],
        linux: false,
        macos: true,
      );
      final ProcessResult r = await Process.run(c.executable, c.args);
      expect(r.exitCode, 7);
      final GroupedCommand missing = groupedCommand(
        'no_such_binary_xyz',
        <String>[],
        linux: false,
        macos: true,
      );
      expect(
        (await Process.run(missing.executable, missing.args)).exitCode,
        127,
      );
    },
  );
}
