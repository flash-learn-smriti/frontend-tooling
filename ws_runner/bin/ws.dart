import 'dart:io';

import 'package:args/args.dart';
import 'package:ws_runner/ws_runner.dart';

Future<void> main(List<String> arguments) async {
  final ArgParser parser = ArgParser()
    ..addCommand(
      'test',
      ArgParser()
        ..addOption('jobs', abbr: 'j')
        ..addOption('shard-index')
        ..addOption('total-shards')
        ..addFlag('coverage', negatable: false)
        ..addFlag('verbose', negatable: false)
        ..addOption('record-timings'),
    )
    ..addCommand(
      'codegen',
      ArgParser()
        ..addOption('env', mandatory: true)
        ..addOption('jobs', abbr: 'j')
        ..addFlag('force', negatable: false),
    )
    ..addCommand('l10n', ArgParser()..addOption('jobs', abbr: 'j'))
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
    final ArgResults? command = parser.parse(arguments).command;
    if (command == null) {
      throw const FormatException(
        'usage: ws <test|codegen|l10n|agents-sync|analytics-sync|'
        'lint [--file <path|dir>]…> '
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

    if (command.name == 'lint') {
      final List<String> files = command['file'] as List<String>;
      if (files.isNotEmpty) {
        exit(
          await runLintFiles(
            Directory.current.path,
            files,
            out: stdout,
            err: stderr,
            fatalWarnings: command['fatal-warnings'] as bool,
          ),
        );
      }
      exit(
        await runLint(
          Directory.current.path,
          runner: const IoProcessRunner(),
          out: stdout,
          base: command['base'] as String?,
          step: command['step'] as String?,
          changesOnly: command['changes-only'] as bool,
          fatalWarnings: command['fatal-warnings'] as bool,
        ),
      );
    }

    if (command.name == 'analytics-sync') {
      exit(
        await runAnalyticsSync(
          Directory.current.path,
          runner: const IoProcessRunner(),
          out: stdout,
          dryRun: command['dry-run'] as bool,
        ),
      );
    }

    if (command.name == 'agents-sync') {
      exit(
        await runAgentsSync(
          Directory.current.path,
          out: stdout,
          check: command['check'] as bool,
          files: command['file'] as List<String>,
        ),
      );
    }

    if (command.name == 'l10n') {
      exit(
        await runL10n(
          TaskOptions(
            root: Directory.current.path,
            cores: Platform.numberOfProcessors,
            jobs: intOf('jobs'),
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
            root: Directory.current.path,
            env: command['env'] as String,
            cores: Platform.numberOfProcessors,
            jobs: intOf('jobs'),
            force: command['force'] as bool,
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
    exit(
      await runTests(
        TestOptions(
          root: Directory.current.path,
          cores: Platform.numberOfProcessors,
          jobs: intOf('jobs'),
          shardIndex: index,
          totalShards: total,
          coverage: command['coverage'] as bool,
          verbose: command['verbose'] as bool,
          recordTimingsTo: command['record-timings'] as String?,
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
