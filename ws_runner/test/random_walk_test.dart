@TestOn('linux || mac-os')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

void main() {
  late Directory root;
  late String script;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('random-walk-test-');
    script = '${Directory.current.path}/bin/random_walk.dart';
    final Directory bin = await Directory('${root.path}/bin').create();
    final File fake = File('${root.path}/fake_just.dart');
    await fake.writeAsString('''
import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> args) async {
  final env = Platform.environment;
  final uri = Uri.parse(env['WALK_TRACE_URL']!);
  final client = HttpClient();
  final options = await client.openUrl('OPTIONS', uri);
  final preflight = await options.close();
  final cors = preflight.headers.value('access-control-allow-origin');
  await preflight.drain<void>();
  final get = await client.getUrl(uri);
  final response = await get.close();
  final config = jsonDecode(await utf8.decoder.bind(response).join());
  final event = {'type': 'step', 'message': 'fixture event'};
  final post = await client.postUrl(uri);
  post.headers.contentType = ContentType.text;
  post.write(jsonEncode(event));
  final ack = await post.close();
  await ack.drain<void>();
  final traces = Directory('build/random-walk').listSync(recursive: true)
      .whereType<File>().where((file) => file.path.endsWith('/trace.jsonl'));
  final persisted = traces.any((file) => file.readAsLinesSync().any(
      (line) => line.isNotEmpty && jsonDecode(line)['message'] == event['message']));
  await File(env['CAPTURE']!).writeAsString(jsonEncode({
    'args': args, 'flow': env['FLOW'], 'url': uri.toString(),
    'device': env['DEVICE'], 'config': config, 'getStatus': response.statusCode,
    'postStatus': ack.statusCode, 'persistedAtAck': persisted, 'cors': cors,
  }));
  client.close();
  stdout.writeln('fake just process output');
  exit(int.parse(env['FAKE_EXIT'] ?? '0'));
}
''');
    final File just = File('${bin.path}/just');
    await just.writeAsString(
      '#!/bin/sh\nexec "${Platform.resolvedExecutable}" "${fake.path}" "\$@"\n',
    );
    final ProcessResult chmod = await Process.run('chmod', <String>[
      '+x',
      just.path,
    ]);
    expect(chmod.exitCode, 0);
  });

  tearDown(() async {
    await root.delete(recursive: true);
  });

  Future<ProcessResult> run(
    List<String> args, {
    Map<String, String> env = const <String, String>{},
  }) => Process.run(
    Platform.resolvedExecutable,
    <String>[script, ...args],
    workingDirectory: root.path,
    includeParentEnvironment: false,
    environment: <String, String>{
      'PATH': '${root.path}/bin:${Platform.environment['PATH']}',
      'HOME': root.path,
      'CAPTURE': '${root.path}/capture.json',
      ...env,
    },
  );

  Future<Map<String, dynamic>> capture() async =>
      jsonDecode(await File('${root.path}/capture.json').readAsString())
          as Map<String, dynamic>;

  test(
    'desktop defaults, persists events before ACK, and saves process output',
    () async {
      final ProcessResult result = await run(<String>['desktop']);
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
      final Map<String, dynamic> recorded = await capture();
      expect(recorded['args'], <String>['SIZES=desktop', 'route-walk']);
      expect(
        recorded['flow'],
        'integration_test/random_walk/random_walk_test.dart',
      );
      final Uri uri = Uri.parse(recorded['url'] as String);
      expect(uri.scheme, 'http');
      expect(InternetAddress.tryParse(uri.host)?.isLoopback, isTrue);
      expect(uri.port, greaterThan(0));
      expect(uri.path != '/' || uri.hasQuery, isTrue);
      expect(recorded['getStatus'], 200);
      expect(recorded['cors'], '*');
      expect(recorded['postStatus'], inInclusiveRange(200, 299));
      expect(recorded['persistedAtAck'], isTrue);
      final Map<String, dynamic> config =
          recorded['config'] as Map<String, dynamic>;
      expect(config['maxSteps'], 100);
      expect(config['maxWalks'], 1);
      expect(config['maxTime'], isNull);
      expect(config['seed'], isA<int>());
      expect(config['seed'] as int, greaterThanOrEqualTo(0));
      final List<File> files = Directory('${root.path}/build/random-walk')
          .listSync(recursive: true)
          .whereType<File>()
          .toList();
      final File trace = files.singleWhere(
        (File f) => f.path.endsWith('/trace.jsonl'),
      );
      expect(trace.parent.parent.path, '${root.path}/build/random-walk');
      expect(jsonDecode((await trace.readAsLines()).single), <String, dynamic>{
        'type': 'step',
        'message': 'fixture event',
      });
      expect(
        files
            .where((File f) => f.path != trace.path)
            .any(
              (File f) =>
                  f.readAsStringSync().contains('fake just process output'),
            ),
        isTrue,
      );
    },
  );

  for (final (String, String, String) platform in <(String, String, String)>[
    ('android', 'route-walk-android', 'mobile'),
    ('web', 'route-walk-web', 'desktop'),
  ]) {
    test('${platform.$1} forwards limits, size and device', () async {
      final ProcessResult result = await run(
        <String>[platform.$1],
        env: <String, String>{
          'MAX_STEPS': '23',
          'MAX_WALKS': '4',
          'MAX_TIME': '15',
          'SEED': '42',
          'SIZES': platform.$1 == 'android' ? 'mobile' : 'narrow',
          'DEVICE': 'device-1',
        },
      );
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
      final Map<String, dynamic> recorded = await capture();
      expect(recorded['args'], <String>[
        'SIZES=${platform.$1 == 'android' ? 'mobile' : 'narrow'}',
        platform.$2,
      ]);
      expect(recorded['device'], 'device-1');
      expect(recorded['config'], <String, dynamic>{
        'maxSteps': 23,
        'maxWalks': 4,
        'maxTime': 15,
        'seed': 42,
      });
    });
    test('${platform.$1} uses its default size', () async {
      final ProcessResult result = await run(<String>[platform.$1]);
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
      expect((await capture())['args'], contains('SIZES=${platform.$3}'));
    });
  }

  test('empty size uses default and invalid sizes are rejected', () async {
    final ProcessResult result = await run(
      <String>['web'],
      env: <String, String>{'SIZES': ''},
    );
    expect(result.exitCode, 0);
    expect((await capture())['args'], <String>[
      'SIZES=desktop',
      'route-walk-web',
    ]);
    for (final String size in <String>['wide', 'desktop,mobile']) {
      expect(
        (await run(
          <String>['web'],
          env: <String, String>{'SIZES': size},
        )).exitCode,
        isNot(0),
      );
    }
  });

  test('android rejects nonmobile size', () async {
    final ProcessResult result = await run(
      <String>['android'],
      env: <String, String>{'SIZES': 'desktop'},
    );
    expect(result.exitCode, isNot(0));
    expect(File('${root.path}/capture.json').existsSync(), isFalse);
  });

  test('time limit without walk limit sends a null walk limit', () async {
    final ProcessResult result = await run(
      <String>['desktop'],
      env: <String, String>{'MAX_TIME': '10'},
    );
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    final Map<String, dynamic> config =
        (await capture())['config'] as Map<String, dynamic>;
    expect(config['maxTime'], 10);
    expect(config['maxWalks'], isNull);
  });

  test(
    'preserves crash exit and uses a unique trace directory per run',
    () async {
      final ProcessResult first = await run(
        <String>['desktop'],
        env: <String, String>{'FAKE_EXIT': '17'},
      );
      expect(first.exitCode, 17, reason: '${first.stdout}\n${first.stderr}');
      final ProcessResult second = await run(<String>['desktop']);
      expect(second.exitCode, 0, reason: '${second.stdout}\n${second.stderr}');
      final List<File> traces = Directory('${root.path}/build/random-walk')
          .listSync(recursive: true)
          .whereType<File>()
          .where((File f) => f.path.endsWith('/trace.jsonl'))
          .toList();
      expect(traces, hasLength(2));
      final List<Map<String, dynamic>> runs = traces
          .map(
            (File trace) => jsonDecode(
              File('${trace.parent.path}/run.json').readAsStringSync(),
            ) as Map<String, dynamic>,
          )
          .toList();
      expect(
        runs.map((Map<String, dynamic> run) => run['exitCode']),
        containsAll(<dynamic>[17, 0]),
      );
      expect(
        runs.every(
          (Map<String, dynamic> run) =>
              run['platform'] == 'desktop' &&
              run['size'] == 'desktop' &&
              run['config'] is Map,
        ),
        isTrue,
      );
      expect(traces.map((File f) => f.parent.path).toSet(), hasLength(2));
    },
  );

  test(
    'rejects invalid platform and positional arguments before running just',
    () async {
      for (final List<String> args in <List<String>>[
        <String>[],
        <String>['ios'],
        <String>['desktop', 'web'],
      ]) {
        expect((await run(args)).exitCode, isNot(0), reason: '$args');
        expect(File('${root.path}/capture.json').existsSync(), isFalse);
      }
    },
  );

  test('rejects invalid limits before running just', () async {
    for (final Map<String, String> env in <Map<String, String>>[
      <String, String>{'MAX_STEPS': '0'},
      <String, String>{'MAX_STEPS': 'abc'},
      <String, String>{'MAX_WALKS': '-1'},
      <String, String>{'MAX_TIME': '0'},
      <String, String>{'SEED': '-1'},
      <String, String>{'SEED': 'abc'},
      <String, String>{'SEED': '9007199254740992'},
    ]) {
      expect(
        (await run(<String>['desktop'], env: env)).exitCode,
        isNot(0),
        reason: '$env',
      );
      expect(File('${root.path}/capture.json').existsSync(), isFalse);
    }
  });

  for (final ProcessSignal signal in <ProcessSignal>[
    ProcessSignal.sigint,
    ProcessSignal.sigterm,
  ]) {
    test(
      '$signal waits for the walk to clean up and records its exit',
      () async {
        final File just = File('${root.path}/bin/just');
        await just.writeAsString(r"""#!/bin/sh
trap 'sleep 0.5; echo cleaned > "$CAPTURE"; exit 143' TERM
echo ready
while :; do sleep 0.05; done
""");
        final Process process = await Process.start(
          Platform.resolvedExecutable,
          <String>[script, 'desktop'],
          workingDirectory: root.path,
          environment: <String, String>{
            'PATH': '${root.path}/bin:${Platform.environment['PATH']}',
            'CAPTURE': '${root.path}/capture.json',
          },
        );
        addTearDown(() => process.kill(ProcessSignal.sigkill));
        final Future<void> errors = process.stderr.drain<void>();
        final Completer<void> ready = Completer<void>();
        final Future<void> output = process.stdout
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .forEach((String line) {
              if (line == 'ready') {
                ready.complete();
              }
            });
        await ready.future.timeout(const Duration(seconds: 20));

        expect(process.kill(signal), isTrue);
        final int code = await process.exitCode.timeout(
          const Duration(seconds: 15),
        );

        expect(code, signal == ProcessSignal.sigint ? 130 : 143);
        expect(
          await File('${root.path}/capture.json').readAsString(),
          'cleaned\n',
        );
        final File metadata = Directory('${root.path}/build/random-walk')
            .listSync(recursive: true)
            .whereType<File>()
            .singleWhere((File file) => file.path.endsWith('/run.json'));
        final Map<String, dynamic> data =
            jsonDecode(await metadata.readAsString()) as Map<String, dynamic>;
        expect(data['exitCode'], code);
        await Future.wait(<Future<void>>[output, errors]);
      },
    );
  }
}
