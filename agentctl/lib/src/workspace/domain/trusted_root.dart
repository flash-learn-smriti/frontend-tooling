import 'package:path/path.dart' as p;

import '../../core/failure_bridge.dart';
import '../../core/result.dart';
import 'file_store.dart';
import 'repositories/git_repository_interface.dart';
import 'shell.dart';
import 'workspace.dart';

/// The trusted root is not at the merge-base the run needs: exit 75, so the
/// launcher moves it.
class RestartNeeded implements Exception {
  RestartNeeded(this.reason);

  final String reason;

  @override
  String toString() => reason;
}

/// Where a run reads agentctl's own files from: the worktree, or under
/// self hosting a clean checkout of the merge-base of `HEAD` with `origin/dev`
/// that `tool/agentctl_trusted.sh` prepared. Dart only verifies it.
class TrustedRoot {
  TrustedRoot(this.dir, this.ref, {required this.files});

  final String dir;

  final FileStore files;

  /// The merge-base commit [dir] is at; null without self hosting.
  final String? ref;

  /// The text of a repository-relative file.
  String read(String rel) => files.read(p.join(dir, rel)).orThrow();

  static Future<TrustedRoot> resolve(
    Workspace ws, {
    required bool selfHosting,
    required Map<String, String> env,
    required GitFor gitFor,
  }) async {
    final dir = env['AGENT_TRUSTED_ROOT'];
    final given = dir != null && dir.isNotEmpty;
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
    final ref = (await gitFor(ws).mergeBase('HEAD', 'origin/dev')).getOrElse(
      (f) => throw GateError(
        'no merge-base of HEAD with origin/dev:\n${tail(f.message, 5)}',
      ),
    );
    final trusted = gitFor(Workspace(dir, ws.shell, files: ws.files));
    final at = (await trusted.head()).getOrElse(
      (f) => throw GateError(
        'AGENT_TRUSTED_ROOT $dir is not a git checkout:\n'
        '${tail(f.message, 5)}',
      ),
    );
    if (at != ref) {
      throw RestartNeeded(
        'the trusted root is at $at, not the merge-base $ref',
      );
    }
    final dirt = (await trusted.dirty()).getOrElse(
      (f) => throw GateError(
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
