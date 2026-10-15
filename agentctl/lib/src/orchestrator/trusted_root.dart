import 'package:path/path.dart' as p;

import '../core/failure_bridge.dart';
import '../result.dart';
import '../shell.dart';
import '../workspace.dart';
import '../workspace/data/io_file_store.dart';
import '../workspace/domain/file_store.dart';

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
  TrustedRoot(this.dir, this.ref, {this.files = const IoFileStore()});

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
  }) async {
    final dir = env['AGENT_TRUSTED_ROOT'];
    final given = dir != null && dir.isNotEmpty;
    if (!selfHosting) {
      if (given) {
        throw GateError(
          'AGENT_TRUSTED_ROOT is set but the committed self_hosting flag is off',
        );
      }
      return TrustedRoot(ws.root, null);
    }
    if (!given) {
      throw GateError('a self-hosted run starts through just chain');
    }
    final base = await ws.git(['merge-base', 'HEAD', 'origin/dev']);
    if (!base.ok) {
      throw GateError(
        'no merge-base of HEAD with origin/dev:\n${tail(base.output, 5)}',
      );
    }
    final ref = base.stdout.trim();
    final at = await _git(ws, dir, ['rev-parse', 'HEAD']);
    if (!at.ok) {
      throw GateError(
        'AGENT_TRUSTED_ROOT $dir is not a git checkout:\n'
        '${tail(at.output, 5)}',
      );
    }
    if (at.stdout.trim() != ref) {
      throw RestartNeeded(
        'the trusted root is at ${at.stdout.trim()}, not the merge-base $ref',
      );
    }
    final status = await _git(ws, dir, ['status', '--porcelain']);
    if (!status.ok || status.stdout.trim().isNotEmpty) {
      throw GateError(
        'the trusted root $dir is not clean:\n${tail(status.output, 10)}',
      );
    }
    return TrustedRoot(dir, ref);
  }

  static Future<ProcResult> _git(Workspace ws, String dir, List<String> args) =>
      ws.shell.run('git', [
        '-c',
        'core.fsmonitor=false',
        '-c',
        'core.hooksPath=/dev/null',
        '-C',
        dir,
        ...args,
      ]);
}
