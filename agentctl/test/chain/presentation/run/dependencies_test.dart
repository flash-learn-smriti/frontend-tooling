import 'package:agentctl/src/chain/presentation/run/dependencies.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/data/io_host_environment.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/data/system_clock.dart';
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
      checkSdk: checkSdk ?? () async => [],
      resolveDependencies: resolveDependencies ?? () async {},
    ),
    store: u.store,
    ws: u.ws,
    infra: InfraRetry(clock: u.clock),
    clock: u.clock,
    host: MapHostEnvironment(const {
      'HOME': '/home/t',
      'PATH': '/usr/bin:/bin',
    }),
    git: GitRepository(u.ws, InfraRetry(clock: const SystemClock())),
  );

  bool isPubGet(String exe, List<String> args) =>
      exe == 'flutter' && args.join(' ') == 'pub get';

  int pubGets() => u.shell.calls.where((c) => isPubGet(c.$1, c.$2)).length;

  void seedDownloads() {
    u.files.createDir('/w/.dart_tool/hooks_runner/shared/download-x/');
  }

  setUp(() => u = RunUnit());

  test('resolve with an SDK change throws a Halt at where whose details list the changed file and say --force, and never resolves (A17)', () async {
    var resolved = 0;
    final d = deps(
      checkSdk: () async => ['bin/flutter'],
      resolveDependencies: () async => resolved++,
    );
    await expectLater(
      d.resolve('01-01/green'),
      throwsA(
        isA<Halt>()
            .having((h) => h.where, 'where', '01-01/green')
            .having((h) => h.reason, 'reason', sdkChangedReason)
            .having(
              (h) => h.details,
              'details',
              allOf(contains('- bin/flutter'), contains('--force')),
            ),
      ),
    );
    expect(resolved, 0);
  });

  test('resolve with an unchanged SDK resolves once (A17)', () async {
    var resolved = 0;
    await deps(resolveDependencies: () async => resolved++).resolve('x');
    expect(resolved, 1);
  });

  test('dependencyHalt says a pubspec declares a dependency source agents may not add, one line per problem (A17)', () {
    final halt = deps().dependencyHalt('dependencies', [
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

  test("pubGet retries a flutter pub get that printed 'Network is unreachable' and returns after the second, successful run (A17)", () async {
    seedDownloads();
    u.shell.onEach(isPubGet, [
      const ProcResult(1, '', 'Network is unreachable'),
      const ProcResult(0, '', ''),
    ]);
    await deps().pubGet();
    expect(pubGets(), 2);
  });

  test('pubGet with a git dependency in packages/demo throws the dependency halt and runs no flutter pub get (A17)', () async {
    seedDownloads();
    u.files.write(
      '/w/packages/demo/pubspec.yaml',
      'name: demo\ndependencies:\n  evil:\n    git: https://example.com/evil.git\n',
    );
    await expectLater(
      deps().pubGet(),
      throwsA(
        isA<Halt>()
            .having((h) => h.where, 'where', 'dependencies')
            .having(
              (h) => h.reason,
              'reason',
              'a pubspec declares a dependency source agents may not add',
            )
            .having(
              (h) => h.details,
              'details',
              contains('packages/demo/pubspec.yaml'),
            ),
      ),
    );
    expect(pubGets(), 0);
  });

  test("pubGet whose flutter pub get fails without a network error throws a non-transient GateError 'flutter pub get failed:' with the output's tail (A17)", () async {
    seedDownloads();
    u.shell.on(isPubGet, const ProcResult(1, '', 'version solving failed'));
    await expectLater(
      deps().pubGet(),
      throwsA(
        isA<GateError>()
            .having((e) => e.transient, 'transient', false)
            .having(
              (e) => e.message,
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
