import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:fpdart/fpdart.dart';

Future<Either<Failure, String>> ghCommand(
  Shell shell,
  String cwd,
  List<String> args, {
  required FileStore files,
  String? input,
  InfraRetry? retry,
}) {
  Future<Either<Failure, String>> once() async {
    final ProcResult r;
    if (input == null) {
      r = await shell.run('gh', args, cwd: cwd);
    } else {
      final String dir = createTempDir('agentctl_gh_', files: files);
      final String inputPath = '$dir/in';
      writeAtomic(inputPath, input, files: files);
      try {
        r = await shell.run('gh', <String>[
          ...args.map((String a) => a == '@INPUT' ? inputPath : a),
        ], cwd: cwd);
      } finally {
        deleteTree(dir, files: files);
      }
    }
    if (!r.ok) {
      return left(
        Failure.gate(
          'gh ${args.take(3).join(' ')} failed: ${r.output}',
          // ponytail: Transient-outage detection reads only the command output,
          // since an issue number in the args may look like an HTTP 502.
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

Future<String> runGh(
  Shell shell,
  String cwd,
  List<String> args, {
  required FileStore files,
  String? input,
  InfraRetry? retry,
}) => ghCommand(
  shell,
  cwd,
  args,
  input: input,
  retry: retry,
  files: files,
).orThrow();
