import 'dart:convert';

/// Output of one finished process.
class ProcResult {
  const ProcResult(this.exitCode, this.stdout, this.stderr);

  /// What a process killed for running past its timeout answers, like
  /// `timeout(1)`.
  static const timedOutCode = 124;

  /// What a process killed for lingering past its [Settle] answers.
  static const settledCode = 125;

  final int exitCode;
  final String stdout;
  final String stderr;

  bool get ok => exitCode == 0;
  bool get timedOut => exitCode == timedOutCode;
  bool get settled => exitCode == settledCode;
  String get output => stderr.isEmpty ? stdout : '$stdout\n$stderr';
}

/// A process whose work is over once it prints a stdout line matching
/// [line], whether or not it exits.
class Settle {
  const Settle(this.line, {this.grace = const Duration(seconds: 30)});

  final Pattern line;

  /// How long it may run on after that line before it is killed.
  final Duration grace;
}

/// Runs processes. An interface so gates can be tested without a toolchain.
abstract interface class Shell {
  Future<ProcResult> run(String executable, List<String> args, {String? cwd});

  /// [run] with [env] added to (or overriding) the inherited environment.
  /// A process still running after [timeout] is killed with its children and
  /// answers [ProcResult.timedOutCode] and the output read so far. With
  /// [settle], one still running [Settle.grace] after its [Settle.line] is
  /// killed the same way and answers [ProcResult.settledCode].
  Future<ProcResult> runWithEnv(
    String executable,
    List<String> args, {
    String? cwd,
    Map<String, String> env,
    Duration? timeout,
    Settle? settle,
  });
}

/// Last [lines] lines of [text], ANSI colours and carriage returns stripped.
String tail(String text, [int lines = 60]) {
  final clean = text
      .replaceAll('\r', '\n')
      .replaceAll(RegExp('\x1B\\[[0-9;]*[a-zA-Z]'), '');
  final all = const LineSplitter().convert(clean);
  return all.skip(all.length > lines ? all.length - lines : 0).join('\n');
}
