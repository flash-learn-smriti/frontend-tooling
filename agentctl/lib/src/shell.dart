import 'dart:convert';
import 'dart:io';

/// Output of one finished process.
class ProcResult {
  const ProcResult(this.exitCode, this.stdout, this.stderr);

  final int exitCode;
  final String stdout;
  final String stderr;

  bool get ok => exitCode == 0;
  String get output => stderr.isEmpty ? stdout : '$stdout\n$stderr';
}

/// Runs processes. An interface so gates can be tested without a toolchain.
abstract interface class Shell {
  Future<ProcResult> run(String executable, List<String> args, {String? cwd});
}

class IoShell implements Shell {
  const IoShell();

  @override
  Future<ProcResult> run(
    String executable,
    List<String> args, {
    String? cwd,
  }) async {
    final ProcessResult result;
    try {
      result = await Process.run(
        executable,
        args,
        workingDirectory: cwd,
        runInShell: Platform.isWindows,
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
      );
    } on ProcessException catch (e) {
      return ProcResult(127, '', e.message);
    }
    return ProcResult(
      result.exitCode,
      result.stdout as String,
      result.stderr as String,
    );
  }
}

/// Last [lines] lines of [text], ANSI colours and carriage returns stripped.
String tail(String text, [int lines = 60]) {
  final clean = text
      .replaceAll('\r', '\n')
      .replaceAll(RegExp('\x1B\\[[0-9;]*[a-zA-Z]'), '');
  final all = const LineSplitter().convert(clean);
  return all.skip(all.length > lines ? all.length - lines : 0).join('\n');
}
