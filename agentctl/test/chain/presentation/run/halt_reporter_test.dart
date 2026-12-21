import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/status_file.dart';
import 'package:agentctl/src/chain/presentation/run/halt_reporter.dart';
import 'package:agentctl/src/chain/presentation/run/run_support.dart';
import 'package:agentctl/src/core/infra_failure.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:test/test.dart';

import '../../../support/fake_github.dart';
import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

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

  const String crashLog = '/state/crash-2026-10-01T09-00-00.000Z.log';

  setUp(() => u = RunUnit());

  test("infraHalt of a failed gh command is an infra Halt 'GitHub unreachable' naming the command (A16)", () {
    final Halt halt = reporter().infraHalt(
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
    final Halt halt = reporter().infraHalt(
      InfraFailure('flutter pub get', 'Connection reset'),
    );

    expect(halt.reason, 'network unreachable');
    expect(halt.infra, isTrue);
    expect(
      halt.details,
      '`flutter pub get` kept failing for 30 minutes: Connection reset',
    );
  });

  test("crashHalt writes a crash log and returns an infra Halt 'orchestrator error: StateError: boom' (A16)", () {
    final Halt halt = reporter().crashHalt(
      StateError('boom'),
      StackTrace.fromString('#0 here'),
    );

    expect(halt.reason, 'orchestrator error: StateError: boom');
    expect(halt.infra, isTrue);
    expect(halt.details, 'Stack trace: `$crashLog`');
    final String? text = u.files.read(crashLog).toNullable();
    expect(text, startsWith('StateError: boom\n'));
    expect(text, contains('#0 here'));
  });

  test('crashHalt whose log cannot be written still returns the infra halt naming the path (A16)', () {
    u.files.createDir(crashLog);

    final Halt halt = reporter().crashHalt(
      StateError('boom'),
      StackTrace.fromString('#0 here'),
    );

    expect(halt.reason, 'orchestrator error: StateError: boom');
    expect(halt.infra, isTrue);
    expect(halt.details, 'Stack trace: `$crashLog`');
  });

  test('recordInterrupt called twice writes one interrupted ledger row and sets the status (A16)', () {
    u.store.update((RunState s) => s.copyWith(currentKey: '01-01/green'));
    final HaltReporter r = reporter()
      ..recordInterrupt()
      ..recordInterrupt();

    final List<LedgerRow> rows = u.ledger.rows();
    expect(rows, hasLength(1));
    expect(
      rows.single,
      isA<InterruptedRow>().having(
        (InterruptedRow row) => row.key,
        'key',
        '01-01/green',
      ),
    );
    expect(
      StatusFile.load(u.paths.status, files: u.files, clock: u.clock)?.state,
      'interrupted',
    );
    expect(r.interruptRecorded, isTrue);
  });
}
