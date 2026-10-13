import 'dart:io';

import 'package:fpdart/fpdart.dart';

import '../../../core/failure.dart';
import '../../../orchestrator/retry.dart';
import '../../../orchestrator/state_file.dart';
import '../../../shell.dart';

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
}) {
  Future<Either<Failure, String>> once() async {
    final ProcResult r;
    if (input == null) {
      r = await shell.run('gh', args, cwd: cwd);
    } else {
      final inputPath =
          '${Directory.systemTemp.createTempSync('agentctl_gh_').path}/in';
      writeAtomic(inputPath, input);
      final file = File(inputPath);
      try {
        r = await shell.run('gh', [
          ...args.map((a) => a == '@INPUT' ? file.path : a),
        ], cwd: cwd);
      } finally {
        file.parent.deleteSync(recursive: true);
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
