import 'package:agentctl/src/core/provide.dart';
import 'package:agentctl/src/feature/domain/local_env.dart'
    show RepoFor, RepoForProvider;
import 'package:agentctl/src/github/domain/repositories/board_for.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/trusted_root.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:get_it/get_it.dart';

void registerRunProviders(GetIt getIt) {
  getIt
    ..registerSingleton(Provide<Workspace>(() => getIt<Workspace>()))
    ..registerSingleton(
      Provide<GitRepositoryInterface>(() => getIt<GitRepositoryInterface>()),
    )
    ..registerSingleton(
      Provide<GitHubRepositoryInterface>(
        () => getIt<GitHubRepositoryInterface>(),
      ),
    )
    ..registerSingleton(
      Provide<ConfigRepositoryInterface>(
        () => getIt<ConfigRepositoryInterface>(),
      ),
    )
    ..registerSingleton(BoardForProvider(() => getIt<BoardFor>()))
    ..registerSingleton(RepoForProvider(() => getIt<RepoFor>()))
    ..registerSingleton(Provide<TrustedRoot>(() => getIt<TrustedRoot>()));
}
