import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

typedef Say = void Function(String line);

typedef RepoFor = Repo Function(
  Workspace ws, {
  String Function(String rel)? read,
});

String get tlsDir => HostProfile.current.tlsDir ?? '';
