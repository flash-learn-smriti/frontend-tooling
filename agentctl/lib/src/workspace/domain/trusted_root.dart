import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

class RestartNeeded implements Exception {
  RestartNeeded(this.reason);

  final String reason;

  @override
  String toString() => reason;
}

class TrustedRoot {
  TrustedRoot(this.dir, this.ref, {required this.files});

  final String dir;

  final FileStore files;

  final String? ref;

  String read(String rel) => files.read(p.join(dir, rel)).orThrow();

  static Future<TrustedRoot> resolve(
    Workspace ws, {
    required bool selfHosting,
    required Map<String, String> env,
    required GitFor gitFor,
  }) async {
    final String? dir = env['AGENT_TRUSTED_ROOT'];
    final bool given = dir != null && dir.isNotEmpty;
    if (!selfHosting) {
      if (given) {
        throw GateError(
          'AGENT_TRUSTED_ROOT is set but the committed self_hosting flag is off',
        );
      }
      return TrustedRoot(ws.root, null, files: ws.files);
    }
    if (!given) {
      throw GateError('a self-hosted run starts through just chain');
    }
    final String ref =
        (await gitFor(ws).mergeBase(
          'HEAD',
          'origin/${HostProfile.current.baseBranch}',
        )).getOrElse(
          (Failure f) => throw GateError(
            'no merge-base of HEAD with origin/${HostProfile.current.baseBranch}:\n${tail(f.message, 5)}',
          ),
        );
    final GitRepositoryInterface trusted = gitFor(
      Workspace(dir, ws.shell, files: ws.files),
    );
    final String at = (await trusted.head()).getOrElse(
      (Failure f) => throw GateError(
        'AGENT_TRUSTED_ROOT $dir is not a git checkout:\n'
        '${tail(f.message, 5)}',
      ),
    );
    if (at != ref) {
      throw RestartNeeded(
        'the trusted root is at $at, not the merge-base $ref',
      );
    }
    final List<String> dirt = (await trusted.dirty()).getOrElse(
      (Failure f) => throw GateError(
        'the trusted root $dir is not clean:\n${tail(f.message, 10)}',
      ),
    );
    if (dirt.isNotEmpty) {
      throw GateError(
        'the trusted root $dir is not clean:\n${dirt.take(10).join('\n')}',
      );
    }
    return TrustedRoot(dir, ref, files: ws.files);
  }
}
