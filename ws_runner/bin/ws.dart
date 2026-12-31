import 'dart:io';

import 'package:args/args.dart';
import 'package:ws_runner/src/stats/stats_report.dart';
import 'package:ws_runner/ws_runner.dart';

Future<void> main(List<String> arguments) async {
  final ArgParser parser = ArgParser()
    ..addOption('root')
    ..addCommand(
      'test',
      ArgParser()
        ..addOption('jobs', abbr: 'j')
        ..addOption('concurrency', abbr: 'c')
        ..addOption('shard-index')
        ..addOption('total-shards')
        ..addFlag('coverage', negatable: false)
        ..addFlag('verbose', negatable: false)
        ..addFlag('bundle', defaultsTo: true)
        ..addOption('record-timings'),
    )
    ..addCommand(
      'codegen',
      ArgParser()
        ..addOption('env', mandatory: true)
        ..addOption('jobs', abbr: 'j')
        ..addFlag('force', negatable: false),
    )
    ..addCommand('env-defines', ArgParser()..addOption('env', mandatory: true))
    ..addCommand('l10n', ArgParser()..addOption('jobs', abbr: 'j'))
    ..addCommand(
      'quality',
      ArgParser()
        ..addMultiOption('file')
        ..addMultiOption('rules')
        ..addOption('evidence')
        ..addFlag('require-evidence', negatable: false)
        ..addFlag('fatal-warnings', negatable: false)
        ..addFlag('list', negatable: false),
    )
    ..addCommand('stats')
    ..addCommand('boundary-report')
    ..addCommand(
      'analytics-sync',
      ArgParser()..addFlag('dry-run', negatable: false),
    )
    ..addCommand(
      'agents-sync',
      ArgParser()
        ..addFlag('check', negatable: false)
        ..addMultiOption('file'),
    )
    ..addCommand(
      'lint',
      ArgParser()
        ..addMultiOption('file')
        ..addOption('base')
        ..addOption('step')
        ..addFlag('changes-only', negatable: false)
        ..addFlag('fatal-warnings', negatable: false),
    );
  try {
    final ArgResults parsed = parser.parse(arguments);
    final ArgResults? command = parsed.command;
    final String root = resolveHostRoot(override: parsed['root'] as String?);
    final HostConfig host = HostConfig.load(root);
    if (command == null) {
      throw const FormatException(
        'usage: ws [--root <dir>] <test|codegen|env-defines --env <name>|l10n|boundary-report|agents-sync|analytics-sync|'
        'lint [--file <path|dir>]…|quality [options]|stats> '
        '[options]',
      );
    }
    int? intOf(String name) {
      final String? v = command[name] as String?;
      if (v == null) {
        return null;
      }
      return int.tryParse(v) ??
          (throw FormatException('--$name needs a number'));
    }

    if (command.name == 'quality') {
      if (command.rest.isNotEmpty) {
        throw FormatException(
          'unexpected quality argument(s): ${command.rest.join(' ')}',
        );
      }
      exit(
        await runQuality(
          root,
          out: stdout,
          err: stderr,
          files: command['file'] as List<String>,
          rules: command['rules'] as List<String>,
          evidence: command['evidence'] as String?,
          requireEvidence: command['require-evidence'] as bool,
          fatalWarnings: command['fatal-warnings'] as bool,
          list: command['list'] as bool,
        ),
      );
    }
    if (command.name == 'lint') {
      final List<String> files = command['file'] as List<String>;
      if (files.isNotEmpty) {
        exit(
          await runLintFiles(
            root,
            files,
            out: stdout,
            err: stderr,
            fatalWarnings: command['fatal-warnings'] as bool,
            host: host,
          ),
        );
      }
      exit(
        await runLint(
          root,
          runner: const IoProcessRunner(),
          out: stdout,
          base: command['base'] as String?,
          step: command['step'] as String?,
          changesOnly: command['changes-only'] as bool,
          host: host,
          fatalWarnings: command['fatal-warnings'] as bool,
        ),
      );
    }

    if (command.name == 'stats') {
      if (command.rest.isNotEmpty) {
        throw FormatException(
          'unexpected stats argument(s): ${command.rest.join(' ')}',
        );
      }
      exit(await runStats(root));
    }

    if (command.name == 'boundary-report') {
      exit(await runBoundaryReport(root: root, out: stdout));
    }

    if (command.name == 'analytics-sync') {
      exit(
        await runAnalyticsSync(
          root,
          runner: const IoProcessRunner(),
          out: stdout,
          dryRun: command['dry-run'] as bool,
          host: host,
        ),
      );
    }

    if (command.name == 'env-defines') {
      exit(
        await runEnvDefines(
          EnvDefinesOptions(
            root: root,
            host: host,
            env: command['env'] as String,
          ),
          runner: const IoProcessRunner(),
          out: stdout,
          err: stderr,
        ),
      );
    }

    if (command.name == 'agents-sync') {
      exit(
        await runAgentsSync(
          root,
          out: stdout,
          check: command['check'] as bool,
          files: command['file'] as List<String>,
          host: host,
        ),
      );
    }

    final MachineResources machine = await probeMachine(
      runner: const IoProcessRunner(),
      workingDirectory: root,
      fallbackCores: Platform.numberOfProcessors,
      operatingSystem: Platform.operatingSystem,
    );

    if (command.name == 'l10n') {
      exit(
        await runL10n(
          TaskOptions(
            root: root,
            cores: machine.cores,
            jobs:
                intOf('jobs') ??
                defaultJobs(machine.cores, memoryBytes: machine.memoryBytes),
          ),
          runner: const IoProcessRunner(),
          out: stdout,
        ),
      );
    }

    if (command.name == 'codegen') {
      exit(
        await runCodegen(
          CodegenOptions(
            root: root,
            env: command['env'] as String,
            force: command['force'] as bool,
            host: host,
          ),
          runner: const IoProcessRunner(),
          out: stdout,
        ),
      );
    }

    final int? index = intOf('shard-index');
    final int? total = intOf('total-shards');
    if ((index == null) != (total == null) ||
        (total != null && (total < 1 || index! < 0 || index >= total))) {
      throw const FormatException(
        '--shard-index and --total-shards go together, 0 <= index < total',
      );
    }
    final TestBudget budget = testBudget(
      machine.cores,
      memoryBytes: machine.memoryBytes,
      availableBytes: machine.availableBytes,
      jobs: intOf('jobs'),
      concurrency: intOf('concurrency'),
    );
    final int? available = machine.availableBytes;
    stdout.writeln(
      'ws test: $budget on ${machine.cores} cores'
      '${available == null ? '' : ', ${(available / bytesPerGiB).toStringAsFixed(1)} GiB free'}',
    );
    final MemoryGate gate = MemoryGate(
      jobBytes: (jobGiB(budget.concurrency) * bytesPerGiB).round(),
      reserveBytes: (availableReserveGiB * bytesPerGiB).round(),
      available: () =>
          availableMemory(operatingSystem: Platform.operatingSystem),
    );
    exit(
      await runTests(
        TestOptions(
          root: root,
          cores: machine.cores,
          jobs: budget.jobs,
          concurrency: budget.concurrency,
          admit: available == null ? null : gate.admit,

          shardIndex: index,
          totalShards: total,
          coverage: command['coverage'] as bool,
          verbose: command['verbose'] as bool,
          bundle: command['bundle'] as bool,
          recordTimingsTo: command['record-timings'] as String?,
          host: host,
        ),
        runner: const IoProcessRunner(),
        out: stdout,
      ),
    );
  } on FormatException catch (e) {
    stderr.writeln(e.message);
    exit(64);
  }
}
