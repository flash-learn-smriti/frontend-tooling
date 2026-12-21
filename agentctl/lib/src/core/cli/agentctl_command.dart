import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/core/cli/report_file.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:args/command_runner.dart';
import 'package:get_it/get_it.dart';

abstract class AgentctlCommand extends Command<int> {
  StringSink out = stdout;

  void say(String line) => stderr.writeln(line);

  String arg(int i, String placeholder) {
    final List<String> rest = argResults!.rest;
    if (i < rest.length) {
      return rest[i];
    }
    throw GateError('$name: missing <$placeholder>\n$usage');
  }
}

abstract class GateCommand extends AgentctlCommand {
  Future<GateResult> gate();

  String reportName(GateResult result) => name;

  String get reportTopic {
    final List<String> rest = argResults!.rest;
    return rest.isEmpty ? '_' : rest.first;
  }

  Workspace get workspace => GetIt.instance<Workspace>();

  @override
  Future<int> run() async {
    final GateResult result = await gate();
    String? report;
    final Workspace ws = workspace;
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
