import 'dart:io';

import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/github/data/datasources/gh_command.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';
import 'package:test/test.dart';

import '../../../support/function_clock.dart';
import '../../../support/recording_shell.dart';

void main() {
  late RecordingShell shell;
  late List<Duration> slept;
  late DateTime clock;
  const ProcResult outage = ProcResult(1, 'HTTP 502: Bad Gateway', '');

  bool gh(String exe, List<String> a) => exe == 'gh';

  setUp(() {
    shell = RecordingShell();
    slept = <Duration>[];
    clock = DateTime.utc(2026, 10, 12);
  });

  test("ghCommand returns gh's trimmed stdout", () async {
    shell.on(gh, const ProcResult(0, '  42\n', ''));
    final Either<Failure, String> r = await ghCommand(
      Workspace('/repo', shell, files: const IoFileStore()),
      <String>['pr', 'list'],
    );
    expect(r, right<Failure, String>('42'));
    expect(shell.calls.single.$2, <String>['pr', 'list']);
    expect(shell.cwds.single, '/repo');
  });

  test('ghCommand replaces @INPUT with a temp file holding the input and '
      'deletes it afterwards', () async {
    final Either<Failure, String> r = await ghCommand(
      Workspace('/repo', shell, files: const IoFileStore()),
      <String>['issue', 'edit', '--body-file', '@INPUT'],
      input: 'the body',
    );
    expect(r.isRight(), isTrue);
    expect(shell.inputs.single, 'the body');
    final String path = shell.calls.single.$2.last as String;
    expect(path, isNot('@INPUT'));
    expect(File(path).existsSync(), isFalse);
    expect(File(path).parent.existsSync(), isFalse);
  });

  test('a failure is Failure.gate naming the first three args and the output '
      '(A1)', () async {
    shell.on(gh, const ProcResult(1, 'no such pull request', ''));
    final Either<Failure, String> r = await ghCommand(
      Workspace('/repo', shell, files: const IoFileStore()),
      <String>['pr', 'list', '--head', 'feat-x'],
    );
    expect(
      r,
      left<Failure, String>(
        const Failure.gate('gh pr list --head failed: no such pull request'),
      ),
    );
  });

  test('an outage-looking failure is transient (A1)', () async {
    shell.on(gh, outage);
    final Either<Failure, String> r = await ghCommand(
      Workspace('/repo', shell, files: const IoFileStore()),
      <String>['pr', 'list', '--head', 'x'],
    );
    expect(
      r,
      left<Failure, String>(
        const Failure.gate(
          'gh pr list --head failed: HTTP 502: Bad Gateway',
          isTransient: true,
        ),
      ),
    );
    expect(shell.calls, hasLength(1));
  });

  test(
    'with a retry an outage is retried and then becomes Failure.infra (A2)',
    () async {
      shell.on(gh, outage);
      final Either<Failure, String> r = await ghCommand(
        Workspace('/repo', shell, files: const IoFileStore()),
        <String>['pr', 'list', '--head', 'x'],
        retry: InfraRetry(
          clock: FunctionClock(() => clock, (Duration d) async {
            slept.add(d);
            clock = clock.add(d);
          }),
        ),
      );
      expect(shell.calls.length, greaterThan(1));
      expect(slept, isNotEmpty);
      expect(
        r,
        left<Failure, String>(
          const Failure.infra(
            'gh pr list --head',
            'gh pr list --head failed: HTTP 502: Bad Gateway',
          ),
        ),
      );
    },
  );
}
