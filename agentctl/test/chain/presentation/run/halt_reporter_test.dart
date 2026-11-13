import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/chain/domain/status_file.dart';
import 'package:agentctl/src/chain/presentation/run/halt_reporter.dart';
import 'package:agentctl/src/chain/presentation/run/run_support.dart';
import 'package:agentctl/src/core/infra_failure.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:test/test.dart';

import '../../../support/fake_github.dart';
import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

/// Shadows dart:core's StateError so the error prints as plain `boom`.
class StateError implements Exception {
  StateError(this.message);

  final String message;

  @override
  String toString() => message;
}

void main() {
  late RunUnit u;

  HaltReporter reporter() => HaltReporter(
    ctx: u.ctx,
    store: u.store,
    ws: u.ws,
    paths: u.paths,
    repo: MockRepo(),
    ledger: u.ledger,
    github: FakeGitHub(),
    status: u.status,
    clock: u.clock,
    support: RunSupport(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      paths: u.paths,
      repo: MockRepo(),
      infra: InfraRetry(clock: u.clock),
      status: u.status,
      clock: u.clock,
    ),
    records: MockRunRecords(),
    reporter: MockGitHubReporter(),
  );

  const crashLog = '/state/crash-2026-10-01T09-00-00.000Z.log';

  setUp(() => u = RunUnit());

  test("infraHalt of a failed gh command is an infra Halt 'GitHub unreachable' whose details name the command, the retry window and the last error (A16)", () {
    final halt = reporter().infraHalt(
      InfraFailure('gh pr comment 7', 'Could not resolve host'),
    );

    expect(halt.reason, 'GitHub unreachable');
    expect(halt.infra, isTrue);
    expect(halt.where, 'preflight');
    expect(
      halt.details,
      '`gh pr comment 7` kept failing for 30 minutes: Could not resolve host',
    );
  });

  test("infraHalt of a failure that is not a gh command is 'network unreachable' (A16)", () {
    final halt = reporter().infraHalt(
      InfraFailure('flutter pub get', 'Connection reset'),
    );

    expect(halt.reason, 'network unreachable');
    expect(halt.infra, isTrue);
    expect(
      halt.details,
      '`flutter pub get` kept failing for 30 minutes: Connection reset',
    );
  });

  test("crashHalt writes the error and the stack to a crash log in the state dir and returns an infra Halt 'orchestrator error: StateError: boom' naming that file (A16)", () {
    final halt = reporter().crashHalt(
      StateError('boom'),
      StackTrace.fromString('#0 here'),
    );

    expect(halt.reason, 'orchestrator error: StateError: boom');
    expect(halt.infra, isTrue);
    expect(halt.details, 'Stack trace: `$crashLog`');
    final text = u.files.read(crashLog).toNullable();
    expect(text, startsWith('StateError: boom\n'));
    expect(text, contains('#0 here'));
  });

  test('crashHalt whose log cannot be written still returns the infra halt, naming the path it could not write (A16)', () {
    u.files.createDir(crashLog);

    final halt = reporter().crashHalt(
      StateError('boom'),
      StackTrace.fromString('#0 here'),
    );

    expect(halt.reason, 'orchestrator error: StateError: boom');
    expect(halt.infra, isTrue);
    expect(halt.details, 'Stack trace: `$crashLog`');
  });

  test('recordInterrupt called twice writes one interrupted ledger row keyed by the current key and sets the status interrupted (A16)', () {
    u.store.update((s) => s.copyWith(currentKey: '01-01/green'));
    final r = reporter()
      ..recordInterrupt()
      ..recordInterrupt();

    final rows = u.ledger.rows();
    expect(rows, hasLength(1));
    expect(rows.single, isA<InterruptedRow>());
    expect((rows.single as InterruptedRow).key, '01-01/green');
    expect(
      StatusFile.load(u.paths.status, files: u.files, clock: u.clock)?.state,
      'interrupted',
    );
    expect(r.interruptRecorded, isTrue);
  });
}
