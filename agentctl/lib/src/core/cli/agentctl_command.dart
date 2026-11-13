import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/core/cli/report_file.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:args/command_runner.dart';
import 'package:get_it/get_it.dart';

/// The base of every agentctl subcommand.
abstract class AgentctlCommand extends Command<int> {
  /// Where JSON lines and text go; the runner sets it.
  StringSink out = stdout;

  /// A progress line on stderr.
  void say(String line) => stderr.writeln(line);

  /// Positional [i] of the parsed arguments, else a [GateError].
  String arg(int i, String placeholder) {
    final rest = argResults!.rest;
    if (i < rest.length) return rest[i];
    throw GateError('$name: missing <$placeholder>\n$usage');
  }
}

/// A command that prints a verdict.
abstract class GateCommand extends AgentctlCommand {
  Future<GateResult> gate();

  /// The report file's name; the command's name unless a gate names it per
  /// step.
  String reportName(GateResult result) => name;

  /// The first positional, or '_'.
  String get reportTopic {
    final rest = argResults!.rest;
    return rest.isEmpty ? '_' : rest.first;
  }

  Workspace get workspace => GetIt.instance<Workspace>();

  @override
  Future<int> run() async {
    final result = await gate();
    String? report;
    final ws = workspace;
    if (ws.exists(Plan.dirOf(reportTopic))) {
      report = writeReport(
        ws.root,
        reportTopic,
        reportName(result),
        result,
        files: ws.files,
      );
    }
    out.writeln(jsonEncode(result.toJson(report: report)));
    return result.ok ? 0 : 1;
  }
}
