import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

Future<void> main(List<String> args) async {
  try {
    exitCode = await run(args);
  } on Object catch (error) {
    stderr.writeln(error);
    exitCode = 2;
  }
}

Future<int> run(List<String> args) async {
  final int separator = args.indexOf('--');
  if (separator < 0 || separator + 1 >= args.length) {
    throw const FormatException(
      'Usage: record_route_walk.dart --root <project> --platform <linux|macos|windows|android|web> --sizes <sizes> --mode <live|offline> --scope <suite|smoke|filtered> --revision <sha> --target <flow> [--target <flow> ...] -- <command> [args ...]',
    );
  }
  final Map<String, String> options = <String, String>{};
  final List<String> targets = <String>[];
  for (int i = 0; i < separator; i++) {
    final String option = args[i];
    if (option == '--target') {
      if (++i >= separator || args[i].isEmpty) {
        throw const FormatException('--target requires a value');
      }
      targets.add(args[i]);
    } else if (<String>[
      '--root',
      '--platform',
      '--sizes',
      '--mode',
      '--scope',
      '--revision',
    ].contains(option)) {
      if (++i >= separator || args[i].isEmpty || options.containsKey(option)) {
        throw FormatException('Invalid or repeated option: $option');
      }
      options[option] = args[i];
    } else {
      throw FormatException('Unknown option: $option');
    }
  }
  final String platform = options['--platform'] ?? '';
  final String mode = options['--mode'] ?? '';
  final String scope = options['--scope'] ?? '';
  if (!<String>[
        'linux',
        'macos',
        'windows',
        'android',
        'web',
      ].contains(platform) ||
      !<String>['live', 'offline'].contains(mode) ||
      !<String>['suite', 'smoke', 'filtered'].contains(scope) ||
      options['--root'] == null ||
      options['--sizes'] == null ||
      options['--revision'] == null ||
      targets.isEmpty) {
    throw const FormatException(
      'Missing or invalid route-walk metadata options',
    );
  }
  final Directory? capture =
      Platform.environment['WALK_CAPTURE_KIND'] == 'random'
      ? null
      : await _newCapture(options['--root']!);
  final Stopwatch stopwatch = Stopwatch()..start();
  final Map<String, Object?> metadata = <String, Object?>{
    'platform': platform,
    'sizes': options['--sizes'],
    'mode': mode,
    'scope': scope,
    'targets': targets,
    'revision': options['--revision'],
    'captured_at': DateTime.now().toUtc().toIso8601String(),
    'exitCode': null,
  };
  final File? metadataFile = capture == null
      ? null
      : File(p.join(capture.path, 'run.json'));
  await metadataFile?.writeAsString(jsonEncode(metadata), flush: true);
  final List<String> command = args.sublist(separator + 1);
  if (capture != null && platform != 'web') {
    final int flutter = command.indexWhere(
      (String value) =>
          p.basenameWithoutExtension(value).toLowerCase() == 'flutter',
    );
    if (flutter >= 0) {
      command.add(
        '--file-reporter=json:${p.join(capture.path, 'events.jsonl')}',
      );
    }
  }
  final int code = await _runChild(command, <String, String>{
    if (platform == 'web') 'WALK_REPORT_DIR': capture?.path ?? '',
  });
  if (metadataFile != null) {
    metadata['exitCode'] = code;
    metadata['duration_ms'] = stopwatch.elapsedMilliseconds;
    final File temporary = File('${metadataFile.path}.tmp');
    await temporary.writeAsString(jsonEncode(metadata), flush: true);
    await temporary.rename(metadataFile.path);
  }
  return code;
}

Future<Directory> _newCapture(String root) async {
  final Directory routeRoot = await Directory(
    p.join(p.absolute(root), 'build', 'route-walk'),
  ).create(recursive: true);
  return routeRoot.createTemp('run-');
}

Future<int> _runChild(List<String> command, Map<String, String> env) async {
  Process? child;
  int code;
  int? interrupted;
  Timer? interruptTimer;
  final List<StreamSubscription<ProcessSignal>> signals =
      <StreamSubscription<ProcessSignal>>[
        ProcessSignal.sigint.watch().listen((_) {
          interrupted ??= 130;
          child?.kill(ProcessSignal.sigint);
          interruptTimer ??= Timer(
            const Duration(seconds: 2),
            () => child?.kill(),
          );
        }),
        if (!Platform.isWindows)
          ProcessSignal.sigterm.watch().listen((_) {
            interrupted ??= 143;
            child?.kill();
          }),
      ];
  try {
    child = await Process.start(
      command.first,
      command.skip(1).toList(),
      mode: ProcessStartMode.inheritStdio,
      environment: env,
      runInShell: Platform.isWindows,
    );
    if (interrupted != null) {
      child.kill(
        interrupted == 130 ? ProcessSignal.sigint : ProcessSignal.sigterm,
      );
    }
    code = await child.exitCode;
  } on ProcessException catch (error) {
    stderr.writeln(error);
    code = 127;
  } finally {
    interruptTimer?.cancel();
    for (final StreamSubscription<ProcessSignal> signal in signals) {
      await signal.cancel();
    }
  }
  return interrupted ?? code;
}
