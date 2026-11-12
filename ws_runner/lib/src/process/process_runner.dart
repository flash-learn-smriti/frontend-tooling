import 'dart:async';
import 'dart:convert';
import 'dart:io';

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
    final process = await Process.start(
      executable,
      arguments,
      workingDirectory: workingDirectory,
      environment: environment,
      runInShell: Platform.isWindows,
    );
    final buffer = StringBuffer();
    final done = Future.wait([
      process.stdout.transform(utf8.decoder).forEach(buffer.write),
      process.stderr.transform(utf8.decoder).forEach(buffer.write),
    ]);
    final code = await process.exitCode;
    await done;
    return ProcessOutput(code, buffer.toString());
  }
}
