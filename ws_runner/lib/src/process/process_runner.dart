import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// The environment variable carrying the running build's hash; never passed on.
const String buildHashVariable = 'WS_BUILD_HASH';

class ProcessOutput {
  const ProcessOutput(this.exitCode, this.output);

  final int exitCode;
  final String output;
}

abstract interface class ProcessRunner {
  Future<ProcessOutput> run(
    String executable,
    List<String> arguments, {
    required String workingDirectory,
    Map<String, String>? environment,
  });
}

class IoProcessRunner implements ProcessRunner {
  const IoProcessRunner();

  @override
  Future<ProcessOutput> run(
    String executable,
    List<String> arguments, {
    required String workingDirectory,
    Map<String, String>? environment,
  }) async {
    final Process process = await Process.start(
      executable,
      arguments,
      workingDirectory: workingDirectory,
      environment: <String, String>{...Platform.environment, ...?environment}
        ..remove(buildHashVariable),
      includeParentEnvironment: false,
      runInShell: Platform.isWindows,
    );
    final StringBuffer buffer = StringBuffer();
    final Future<List<void>> done = Future.wait(<Future<void>>[
      process.stdout.transform(utf8.decoder).forEach(buffer.write),
      process.stderr.transform(utf8.decoder).forEach(buffer.write),
    ]);
    final int code = await process.exitCode;
    await done;
    return ProcessOutput(code, buffer.toString());
  }
}
