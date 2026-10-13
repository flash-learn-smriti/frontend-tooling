import '../github/domain/repositories/board_repository_interface.dart';

/// The Smriti GitHub Projects board. Items are issues, named by their number;
/// PRs stay off it — they link to their issue instead.
// ponytail: stays until agentctl_commands moves its users.
typedef Board = BoardRepositoryInterface;
