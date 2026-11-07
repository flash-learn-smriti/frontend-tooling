import 'package:fpdart/fpdart.dart';

import '../../../core/failure.dart';
import '../../../core/failure_bridge.dart';
import '../../../workspace/domain/file_store.dart';
import '../../../workspace/domain/retry.dart';
import '../../../workspace/domain/shell.dart';
import '../../../workspace/domain/state_file.dart';

/// Runs `gh` in [cwd] and returns its trimmed stdout, or a [Failure]. A literal
/// `@INPUT` arg is replaced by a temp file holding [input]. A failure is
/// transient when the output reads like an outage; with a [retry] it is tried
/// again until the budget is spent ([Failure.infra]).
Future<Either<Failure, String>> ghCommand(
  Shell shell,
  String cwd,
  List<String> args, {
  String? input,
  InfraRetry? retry,
  required FileStore files,
}) {
  Future<Either<Failure, String>> once() async {
    final ProcResult r;
    if (input == null) {
      r = await shell.run('gh', args, cwd: cwd);
    } else {
      final dir = createTempDir('agentctl_gh_', files: files);
      final inputPath = '$dir/in';
      writeAtomic(inputPath, input, files: files);
      try {
        r = await shell.run('gh', [
          ...args.map((a) => a == '@INPUT' ? inputPath : a),
        ], cwd: cwd);
      } finally {
        deleteTree(dir, files: files);
      }
    }
    if (!r.ok) {
      return left(
        Failure.gate(
          'gh ${args.take(3).join(' ')} failed: ${r.output}',
          // The output only: an issue number in args may look like a 502.
          isTransient: transientText(r.output),
        ),
      );
    }
    return right(r.stdout.trim());
  }

  return retry == null
      ? once()
      : retry.runEither('gh ${args.take(3).join(' ')}', once);
}

/// Runs `gh`; a literal `@INPUT` arg is replaced by a temp file holding
/// [input]. A failure throws [GateError], [GateError.transient] when the
/// output reads like a network or GitHub outage; with a [retry] such a failure
/// is tried again until its budget is spent ([InfraFailure]). Returns trimmed
/// stdout.
Future<String> runGh(
  Shell shell,
  String cwd,
  List<String> args, {
  String? input,
  InfraRetry? retry,
  required FileStore files,
}) => ghCommand(
  shell,
  cwd,
  args,
  input: input,
  retry: retry,
  files: files,
).orThrow();
