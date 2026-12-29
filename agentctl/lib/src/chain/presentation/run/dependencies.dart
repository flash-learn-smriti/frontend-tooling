import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/deps.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Halt;
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/sdk_manifest.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

// quality-ignore: dependency-fan-out — the dependency resolver needs the host environment, git and clock that the pub get and SDK check read
@LazySingleton(scope: 'run')
class Dependencies with RunAccess {
  Dependencies({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.infra,
    required this.host,
    required this.git,
    required this.clock,
  }) {
    resolveDependencies = ctx.resolveDependencies ?? pubGet;
    checkSdk =
        ctx.checkSdk ?? () => verifySdk(sdk, host: host, files: ws.files);
  }

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final InfraRetry infra;
  final HostEnvironment host;
  final GitRepositoryInterface git;
  final Clock clock;

  /// ponytail: Runs `flutter pub get` outside the sandbox, since the sandbox is
  /// offline and sandboxed gates resolve packages offline.
  late final Future<void> Function() resolveDependencies;

  late final Future<List<String>> Function() checkSdk;

  Future<void> resolve(String where) async {
    final List<String> changed = await checkSdk();
    if (changed.isNotEmpty) {
      throw Halt(
        where,
        sdkChangedReason,
        details: sdkChangedDetails(sdk, changed, host: host, files: ws.files),
      );
    }
    await resolveDependencies();
  }

  Future<void> pubGet() =>
      infra.run('${HostProfile.current.commands.deps}', () async {
        final GateResult r = await deps(
          ws,
          sdk: sdk,
          selfHosting: selfHosting,
          host: host,
          git: git,
          clock: clock,
        );
        if (r.ok) {
          return;
        }
        final Object? problems = r.data['problems'];
        if (problems is List) {
          throw dependencyHalt('dependencies', problems);
        }
        throw GateError(
          '${HostProfile.current.commands.deps} failed:\n${r.data['tail']}',
          transient: r.data['transient'] == true,
        );
      });

  Halt dependencyHalt(String where, List<Object?> problems) => Halt(
    where,
    'a pubspec declares a dependency source agents may not add',
    details: <String>[for (final Object? problem in problems) '- $problem']
        .join('\n'),
  );
}
