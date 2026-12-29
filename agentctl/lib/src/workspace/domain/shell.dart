import 'dart:convert';

// quality-ignore: parameter-count — Shell.runWithEnv is the port signature that IoShell and every fake shell implement, so its named options stay as they are.

class ProcResult {
  const ProcResult(this.exitCode, this.stdout, this.stderr);

  static const int timedOutCode = 124;

  static const int settledCode = 125;

  final int exitCode;
  final String stdout;
  final String stderr;

  bool get ok => exitCode == 0;
  bool get timedOut => exitCode == timedOutCode;
  bool get settled => exitCode == settledCode;
  String get output => stderr.isEmpty ? stdout : '$stdout\n$stderr';
}

class Settle {
  const Settle(this.line, {this.grace = const Duration(seconds: 30)});

  final Pattern line;

  final Duration grace;
}

abstract interface class Shell {
  Future<ProcResult> run(String executable, List<String> args, {String? cwd});

  Future<ProcResult> runWithEnv(
    String executable,
    List<String> args, {
    String? cwd,
    Map<String, String> env,
    Duration? timeout,
    Settle? settle,
  });
}

String tail(String text, [int lines = 60]) {
  final String clean = text
      .replaceAll('\r', '\n')
      .replaceAll(RegExp('\x1B\\[[0-9;]*[a-zA-Z]'), '');
  final List<String> all = const LineSplitter().convert(clean);
  return all.skip(all.length > lines ? all.length - lines : 0).join('\n');
}
