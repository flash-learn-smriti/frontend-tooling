// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// **************************************************************************
// InjectableConfigGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:agentctl/src/gates/data/run_sh_launcher.dart' as _i653;
import 'package:agentctl/src/gates/domain/sandbox_launcher.dart' as _i768;
import 'package:agentctl/src/github/data/repositories/github_repository.dart'
    as _i558;
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart'
    as _i983;
import 'package:agentctl/src/orchestrator/paths.dart' as _i561;
import 'package:agentctl/src/orchestrator/retry.dart' as _i129;
import 'package:agentctl/src/shell.dart' as _i427;
import 'package:agentctl/src/workspace.dart' as _i30;
import 'package:agentctl/src/workspace/data/io_file_store.dart' as _i824;
import 'package:agentctl/src/workspace/data/io_lock_store.dart' as _i88;
import 'package:agentctl/src/workspace/data/io_process_control.dart' as _i636;
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart'
    as _i909;
import 'package:agentctl/src/workspace/data/system_clock.dart' as _i742;
import 'package:agentctl/src/workspace/domain/clock.dart' as _i1015;
import 'package:agentctl/src/workspace/domain/file_store.dart' as _i117;
import 'package:agentctl/src/workspace/domain/lock_store.dart' as _i967;
import 'package:agentctl/src/workspace/domain/process_control.dart' as _i611;
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart'
    as _i811;
import 'package:get_it/get_it.dart' as _i174;
import 'package:injectable/injectable.dart' as _i526;

extension GetItInjectableX on _i174.GetIt {
  // initializes the registration of main-scope dependencies inside of GetIt
  _i174.GetIt init({
    String? environment,
    _i526.EnvironmentFilter? environmentFilter,
  }) {
    final gh = _i526.GetItHelper(this, environment, environmentFilter);
    gh.factory<_i811.GitRepositoryInterface>(
      () => _i909.GitRepository(gh<_i30.Workspace>(), gh<_i129.InfraRetry>()),
    );
    gh.factory<_i983.GitHubRepositoryInterface>(
      () =>
          _i558.GitHubRepository(gh<_i30.Workspace>(), gh<_i129.InfraRetry>()),
    );
    gh.lazySingleton<_i117.FileStore>(() => const _i824.IoFileStore());
    gh.factory<_i768.SandboxLauncher>(
      () => _i653.RunShLauncher(gh<_i427.Shell>(), gh<_i561.StatePaths>()),
    );
    gh.lazySingleton<_i1015.Clock>(() => const _i742.SystemClock());
    gh.lazySingleton<_i967.LockStore>(() => const _i88.IoLockStore());
    gh.lazySingleton<_i611.ProcessControl>(
      () => _i636.IoProcessControl(gh<_i1015.Clock>()),
    );
    return this;
  }
}
