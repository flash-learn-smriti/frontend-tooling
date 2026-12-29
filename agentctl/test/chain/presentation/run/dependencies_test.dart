import 'package:agentctl/src/chain/presentation/run/dependencies.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/data/io/io_host_environment.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/sdk_manifest.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:test/test.dart';

import '../../../support/run_unit.dart';

void main() {
  late RunUnit u;

  Dependencies deps({
    Future<List<String>> Function()? checkSdk,
    Future<void> Function()? resolveDependencies,
  }) => Dependencies(
    ctx: u.ctx.copyWith(
      checkSdk: checkSdk ?? () async => <String>[],
      resolveDependencies: resolveDependencies ?? () async {},
    ),
    store: u.store,
    ws: u.ws,
    infra: InfraRetry(clock: u.clock),
    clock: u.clock,
    host: const MapHostEnvironment(<String, String>{
      'HOME': '/home/t',
      'XDG_STATE_HOME': '/home/t/.state',
      'PATH': '/usr/bin:/bin',
    }),
    git: GitRepository(u.ws, InfraRetry(clock: const SystemClock())),
  );

  bool isPubGet(String exe, List<String> args) =>
      exe == 'flutter' && args.join(' ') == 'pub get';

  int pubGets() => u.shell.calls
      .where(((String, List<dynamic>) c) => isPubGet(c.$1, c.$2.cast<String>()))
      .length;

  void seedDownloads() {
    u.files.createDir('/w/.dart_tool/hooks_runner/shared/download-x/');
  }

  setUp(() => u = RunUnit());

  test('resolve with an SDK change throws a Halt naming the changed file and --force, never resolves (A17)', () async {
    int resolved = 0;
    final Dependencies d = deps(
      checkSdk: () async => <String>['bin/flutter'],
      resolveDependencies: () async => resolved++,
    );
    await expectLater(
      d.resolve('01-01/green'),
      throwsA(
        isA<Halt>()
            .having((Halt h) => h.where, 'where', '01-01/green')
            .having((Halt h) => h.reason, 'reason', sdkChangedReason)
            .having(
              (Halt h) => h.details,
              'details',
              allOf(contains('- bin/flutter'), contains('--force')),
            ),
      ),
    );
    expect(resolved, 0);
  });

  test('resolve with an unchanged SDK resolves once (A17)', () async {
    int resolved = 0;
    await deps(resolveDependencies: () async => resolved++).resolve('x');
    expect(resolved, 1);
  });

  test('dependencyHalt names a pubspec that declares a dependency source agents may not add (A17)', () {
    final Halt halt = deps().dependencyHalt('dependencies', <Object?>[
      'packages/a/pubspec.yaml: dependencies.x (a git source)',
      'packages/b/pubspec.yaml: dependencies.y (a hosted url)',
    ]);
    expect(halt.where, 'dependencies');
    expect(
      halt.reason,
      'a pubspec declares a dependency source agents may not add',
    );
    expect(
      halt.details,
      '- packages/a/pubspec.yaml: dependencies.x (a git source)\n'
      '- packages/b/pubspec.yaml: dependencies.y (a hosted url)',
    );
  });

  test("pubGet retries flutter pub get after 'Network is unreachable' and returns on the second run (A17)", () async {
    seedDownloads();
    u.shell.onEach(isPubGet, <ProcResult>[
      const ProcResult(1, '', 'Network is unreachable'),
      const ProcResult(0, '', ''),
    ]);
    await deps().pubGet();
    expect(pubGets(), 2);
  });

  test('pubGet with a git dependency in packages/demo throws the halt and runs no pub get (A17)', () async {
    seedDownloads();
    u.files.write(
      '/w/packages/demo/pubspec.yaml',
      'name: demo\ndependencies:\n  evil:\n    git: https://example.com/evil.git\n',
    );
    await expectLater(
      deps().pubGet(),
      throwsA(
        isA<Halt>()
            .having((Halt h) => h.where, 'where', 'dependencies')
            .having(
              (Halt h) => h.reason,
              'reason',
              'a pubspec declares a dependency source agents may not add',
            )
            .having(
              (Halt h) => h.details,
              'details',
              contains('packages/demo/pubspec.yaml'),
            ),
      ),
    );
    expect(pubGets(), 0);
  });

  test('pubGet fails on a non-network error with a non-transient GateError carrying the output tail (A17)', () async {
    seedDownloads();
    u.shell.on(isPubGet, const ProcResult(1, '', 'version solving failed'));
    await expectLater(
      deps().pubGet(),
      throwsA(
        isA<GateError>()
            .having((GateError e) => e.transient, 'transient', false)
            .having(
              (GateError e) => e.message,
              'message',
              allOf(
                startsWith('flutter pub get failed:\n'),
                contains('version solving failed'),
              ),
            ),
      ),
    );
    expect(pubGets(), 1);
  });
}
