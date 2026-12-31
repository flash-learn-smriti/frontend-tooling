import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

Future<void> main(List<String> args) async {
  try {
    exitCode = await run(args);
  } on Object catch (error) {
    stderr.writeln(error);
    exitCode = 1;
  }
}

Future<int> run(List<String> args) async {
  if (args.length != 1 ||
      !<String>['desktop', 'web', 'android'].contains(args[0])) {
    throw const FormatException('Usage: random_walk.dart desktop|web|android');
  }
  final Map<String, String> env = Platform.environment;
  int? limit(String name, {int? fallback, bool allowZero = false}) {
    final String? value = env[name];
    if (value == null) {
      return fallback;
    }
    final int? parsed = int.tryParse(value);
    if (parsed == null || parsed < (allowZero ? 0 : 1)) {
      throw FormatException('Invalid $name: $value');
    }
    return parsed;
  }

  final Random random = Random.secure();
  final Map<String, int?> config = <String, int?>{
    'maxSteps': limit('MAX_STEPS', fallback: 100),
    'maxWalks': limit(
      'MAX_WALKS',
      fallback: env.containsKey('MAX_TIME') ? null : 1,
    ),
    'maxTime': limit('MAX_TIME'),
    'seed': limit('SEED', fallback: random.nextInt(1 << 32), allowZero: true),
  };
  if (config['seed']! > 9007199254740991) {
    throw const FormatException(
      'SEED exceeds the JavaScript safe integer limit',
    );
  }
  final String platform = args.single;
  final String size = env['SIZES'] == null || env['SIZES']!.isEmpty
      ? (platform == 'android' ? 'mobile' : 'desktop')
      : env['SIZES']!;
  if (!<String>['desktop', 'narrow', 'mobile'].contains(size)) {
    throw FormatException('Invalid SIZES: $size');
  }
  if (platform == 'android' && size != 'mobile') {
    throw const FormatException('Android requires SIZES=mobile');
  }
  final Stopwatch stopwatch = Stopwatch()..start();
  final Directory directory = await Directory('build/random-walk')
      .create(recursive: true);
  final Directory runDirectory = await directory.createTemp('run-');
  stdout.writeln('Results: ${runDirectory.path}');
  final File trace = File('${runDirectory.path}/trace.jsonl');
  await trace.writeAsString('');
  final IOSink log = File('${runDirectory.path}/output.log').openWrite();
  final File metadata = File('${runDirectory.path}/run.json');
  String? revision;
  try {
    final ProcessResult git = await Process.run('git', <String>[
      'rev-parse',
      'HEAD',
    ], workingDirectory: Directory.current.path);
    if (git.exitCode == 0) {
      final String value = (git.stdout as String).trim();
      if (value.isNotEmpty) {
        revision = value;
      }
    }
  } on ProcessException {
    revision = null;
  }
  final Map<String, Object?> runData = <String, Object?>{
    'platform': platform,
    'size': size,
    'config': config,
    'mode': env['LIVE'] == '1' ? 'live' : 'offline',
    if (revision case final String value) 'revision': value,
    'captured_at': DateTime.now().toUtc().toIso8601String(),
    'exitCode': null,
  };
  await metadata.writeAsString(jsonEncode(runData), flush: true);
  final String token = List<int>.generate(
    32,
    (int _) => random.nextInt(256),
  ).map((int byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  final HttpServer server = await HttpServer.bind(
    InternetAddress.loopbackIPv4,
    0,
  );
  Object? serverError;
  Future<void> serve() async {
    try {
      await for (final HttpRequest request in server) {
        try {
          final HttpResponse response = request.response;
          if (request.uri.path != '/$token') {
            response.statusCode = HttpStatus.notFound;
          } else {
            response.headers.set('Access-Control-Allow-Origin', '*');
            response.headers.set(
              'Access-Control-Allow-Methods',
              'GET, POST, OPTIONS',
            );
            response.headers.set(
              'Access-Control-Allow-Headers',
              'Content-Type',
            );
            if (request.method == 'OPTIONS') {
              response.statusCode = HttpStatus.noContent;
            } else if (request.method == 'GET') {
              response.headers.contentType = ContentType.json;
              response.write(jsonEncode(config));
            } else if (request.method == 'POST') {
              final String body = await utf8.decoder
                  .bind(request)
                  .join()
                  .timeout(const Duration(seconds: 10));
              final dynamic event = jsonDecode(body);
              await trace.writeAsString(
                '${jsonEncode(event)}\n',
                mode: FileMode.append,
                flush: true,
              );
            } else {
              response.statusCode = HttpStatus.methodNotAllowed;
            }
          }
          await response.close();
        } on Object catch (error) {
          serverError = error;
          request.response.statusCode = HttpStatus.internalServerError;
          await request.response.close();
        }
      }
    } on Object catch (error) {
      serverError = error;
    }
  }

  final Future<void> serverDone = serve();
  int code = 1;
  int? interrupted;
  Process? active;
  Timer? stopTimer;
  final List<StreamSubscription<ProcessSignal>> signals =
      <StreamSubscription<ProcessSignal>>[
        ProcessSignal.sigint.watch().listen((_) {
          interrupted ??= 130;
          stopTimer ??= Timer(const Duration(seconds: 2), () => active?.kill());
        }),
        if (!Platform.isWindows)
          ProcessSignal.sigterm.watch().listen((_) {
            interrupted ??= 143;
            active?.kill();
          }),
      ];
  try {
    final String recipe = platform == 'desktop'
        ? 'route-walk'
        : 'route-walk-$platform';
    final Process process = await Process.start(
      'just',
      <String>['SIZES=$size', recipe],
      environment: <String, String>{
        ...env,
        'FLOW': 'integration_test/random_walk/random_walk_test.dart',
        'WALK_CAPTURE_KIND': 'random',
        'WALK_TRACE_URL': 'http://127.0.0.1:${server.port}/$token',
      },
    );
    active = process;
    if (interrupted != null) {
      process.kill();
    }
    final StreamSubscription<List<int>> output = process.stdout.listen((
      List<int> data,
    ) {
      stdout.add(data);
      log.add(data);
    });
    final StreamSubscription<List<int>> errors = process.stderr.listen((
      List<int> data,
    ) {
      stderr.add(data);
      log.add(data);
    });
    final Future<void> outputDone = output.asFuture<void>();
    final Future<void> errorsDone = errors.asFuture<void>();
    code = await process.exitCode;
    try {
      await Future.wait(<Future<void>>[outputDone, errorsDone])
          .timeout(const Duration(seconds: 10));
    } finally {
      await output.cancel();
      await errors.cancel();
    }
  } on Object catch (error) {
    if (code == 0) {
      code = 1;
    }
    stderr.writeln(error);
    log.writeln(error);
  } finally {
    stopTimer?.cancel();
    for (final StreamSubscription<ProcessSignal> signal in signals) {
      await signal.cancel();
    }
    code = interrupted ?? code;
    await server.close(force: true);
    await serverDone;
    await log.close();
    if (serverError != null) {
      stderr.writeln(serverError);
      if (code == 0) {
        code = 1;
      }
    }
    runData['exitCode'] = code;
    runData['duration_ms'] = stopwatch.elapsedMilliseconds;
    final File temporaryMetadata = File('${metadata.path}.tmp');
    await temporaryMetadata.writeAsString(jsonEncode(runData), flush: true);
    await temporaryMetadata.rename(metadata.path);
  }
  return code;
}
