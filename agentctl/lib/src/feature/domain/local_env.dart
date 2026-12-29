import 'package:agentctl/src/core/provide.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

typedef Say = void Function(String line);

typedef RepoFor = Repo Function(
  Workspace ws, {
  String Function(String rel)? read,
});

class RepoForProvider extends Provide<RepoFor> {
  const RepoForProvider(super.look);
}
