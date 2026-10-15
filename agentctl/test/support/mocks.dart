import 'package:agentctl/src/github/domain/repositories/board_repository_interface.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/orchestrator/claude.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/process_control.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:mocktail/mocktail.dart';

class MockClock extends Mock implements Clock {}

class MockFileStore extends Mock implements FileStore {}

class MockProcessControl extends Mock implements ProcessControl {}

class MockGitRepositoryInterface extends Mock
    implements GitRepositoryInterface {}

class MockGitHubRepositoryInterface extends Mock
    implements GitHubRepositoryInterface {}

class MockBoardRepositoryInterface extends Mock
    implements BoardRepositoryInterface {}

class MockAgentRunner extends Mock implements AgentRunner {}
