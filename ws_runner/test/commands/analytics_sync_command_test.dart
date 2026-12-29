import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import '../support/fixture_host.dart';

const Map<String, Object?> _catalogue = <String, Object?>{
  'events': <Object?>[
    <String, Object?>{
      'id': 'card_created',
      'owner': 'feature_card',
      'description': 'A card was created.',
      'properties': <Object?>[
        <String, Object?>{
          'key': 'tag_count',
          'type': 'numeric',
          'description': 'Tags on the card.',
        },
      ],
    },
    <String, Object?>{
      'id': 'deck_created',
      'owner': 'feature_deck',
      'description': 'A deck was created.',
      'properties': <Object?>[
        <String, Object?>{
          'key': 'surface',
          'type': 'string',
          'description': 'Where the deck was created.',
        },
      ],
    },
  ],
};

const Map<String, Object?> _oldLock = <String, Object?>{
  'events': <Object?>[],
  'screens': <Object?>[],
  'flags': <Object?>[],
};

const String _cardCreated =
    '{"eventName":"card_created","data":{"description":"A card was created.",'
    '"tags":["feature_card"],"verified":true}}';
const String _deckCreated =
    '{"eventName":"deck_created","data":{"description":"A deck was created.",'
    '"tags":["feature_deck"],"verified":true}}';
const String _surface =
    '{"propertyName":"surface","data":{"description":"Where the deck was '
    'created.","property_type":"String"}}';
const String _tagCount =
    '{"propertyName":"tag_count","data":{"description":"Tags on the card.",'
    '"property_type":"Numeric"}}';

const Map<String, String> _nodeEnvironment = <String, String>{
  'NODE_OPTIONS':
      '--dns-result-order=ipv4first --no-network-family-autoselection',
};

class _RecordingFiles implements HostFiles {
  final List<String> paths = <String>[];

  @override
  File file(String path) {
    paths.add(path);
    return const IoHostFiles().file(path);
  }

  @override
  Directory directory(String path) {
    paths.add(path);
    return const IoHostFiles().directory(path);
  }
}

class _Runner implements ProcessRunner {
  _Runner({this.checkExit = 0, this.failEvent, this.unseen = const <String>{}});

  final int checkExit;
  final String? failEvent;
  final Set<String> unseen;
  final List<(String, List<String>, String, Map<String, String>?)> calls =
      <(String, List<String>, String, Map<String, String>?)>[];

  @override
  Future<ProcessOutput> run(
    String executable,
    List<String> arguments, {
    required String workingDirectory,
    Map<String, String>? environment,
  }) async {
    calls.add((executable, arguments, workingDirectory, environment));
    if (executable != 'posthog-cli') {
      return ProcessOutput(checkExit, 'check output');
    }
    if (arguments.contains('read-data-schema')) {
      return const ProcessOutput(
        0,
        r'"events:\n- `card_created`\n- `legacy_event`\n"',
      );
    }
    final String payload = arguments.last;
    if (failEvent != null && payload.contains('"$failEvent"')) {
      return const ProcessOutput(1, 'Error: boom');
    }
    for (final String name in unseen) {
      if (payload.contains('"$name"')) {
        return ProcessOutput(1, 'Error: Property definition not found: $name');
      }
    }
    return const ProcessOutput(0, '{}');
  }
}

void main() {
  late Directory tmp;
  late File lockFile;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('ws_analytics_command_');
    File(p.join(tmp.path, kFixtureHost.analytics!.catalogue))
      ..createSync(recursive: true)
      ..writeAsStringSync(jsonEncode(_catalogue));
    lockFile = File(p.join(tmp.path, kFixtureHost.analytics!.frozen))
      ..createSync(recursive: true)
      ..writeAsStringSync(jsonEncode(_oldLock));
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  List<String> frozenEventIds() {
    final Map<String, Object?> lock =
        jsonDecode(lockFile.readAsStringSync()) as Map<String, Object?>;
    return <String>[
      for (final Object? e in lock['events']! as List<Object?>)
        (e! as Map<String, Object?>)['id']! as String,
    ];
  }

  test('refuses with the analytics hint and runs nothing when tooling.yaml '
      'has no analytics section', () async {
    final _Runner runner = _Runner();
    final StringBuffer out = StringBuffer();

    final int code = await runAnalyticsSync(
      tmp.path,
      host: HostConfig.parse('', root: tmp.path),
      runner: runner,
      out: out,
    );

    expect(code, 1);
    expect(
      out.toString(),
      'ANALYTICS SYNC REFUSED: set `analytics:` (catalogue, frozen, app) '
      'in tooling.yaml\n',
    );
    expect(runner.calls, isEmpty);
  });

  test('a failing frozen-lock check refuses before any PostHog call and '
      'leaves the lock alone', () async {
    final _Runner runner = _Runner(checkExit: 1);
    final StringBuffer out = StringBuffer();

    final int code = await runAnalyticsSync(
      tmp.path,
      host: kFixtureHost,
      runner: runner,
      out: out,
    );

    expect(code, 1);
    expect(
      out.toString(),
      'check output\n'
      'ANALYTICS SYNC REFUSED: apps/demo/test/analytics/catalogue_test.dart '
      'fails; fix the catalogue or the frozen lock first\n',
    );
    expect(runner.calls, hasLength(1));
    final (String exe, List<String> args, String dir, _) = runner.calls.single;
    expect(exe, 'flutter');
    expect(args, <String>[
      'test',
      '--no-pub',
      'test/analytics/catalogue_test.dart',
    ]);
    expect(p.normalize(dir), p.normalize(p.join(tmp.path, 'apps/demo')));
    expect(lockFile.readAsStringSync(), jsonEncode(_oldLock));
  });

  test('a dart SDK host runs the frozen-lock check with dart test and no '
      '--no-pub flag', () async {
    final _Runner runner = _Runner();

    await runAnalyticsSync(
      tmp.path,
      host: HostConfig.parse(
        kFixtureHostYaml.replaceFirst('sdk: flutter', 'sdk: dart'),
        root: tmp.path,
      ),
      runner: runner,
      out: StringBuffer(),
    );

    final (String exe, List<String> args, _, _) = runner.calls.first;
    expect(exe, 'dart');
    expect(args, <String>['test', 'test/analytics/catalogue_test.dart']);
  });

  test('a clean sync pushes every call with the IPv4 environment, freezes '
      'both events and reports the unknown event', () async {
    final _Runner runner = _Runner();
    final StringBuffer out = StringBuffer();

    final int code = await runAnalyticsSync(
      tmp.path,
      host: kFixtureHost,
      runner: runner,
      out: out,
    );

    expect(code, 0);
    expect(
      out.toString(),
      'Events PostHog has seen that the catalogue lacks:\n'
      '  legacy_event\n'
      'ANALYTICS SYNC DONE  (4/4 calls, 0 not seen yet, 2 events frozen)\n',
    );
    final List<(String, List<String>, String, Map<String, String>?)> posthog =
        runner.calls
            .where(
              ((String, List<String>, String, Map<String, String>?) e) =>
                  e.$1 == 'posthog-cli',
            )
            .toList();
    expect(posthog, hasLength(5));
    expect(
      posthog
          .take(4)
          .map(
            ((String, List<String>, String, Map<String, String>?) e) =>
                e.$2.last,
          )
          .toList()
        ..sort(),
      <String>[_cardCreated, _deckCreated, _surface, _tagCount]..sort(),
    );
    for (final (String _, List<String> _, String dir, Map<String, String>? env)
        in posthog) {
      expect(p.normalize(dir), p.normalize(tmp.path));
      expect(env, _nodeEnvironment);
    }
    expect(jsonDecode(lockFile.readAsStringSync()), <String, Object?>{
      'events': <Object?>[
        <String, Object?>{
          'id': 'card_created',
          'properties': <Object?>[
            <String, Object?>{'key': 'tag_count', 'type': 'numeric'},
          ],
        },
        <String, Object?>{
          'id': 'deck_created',
          'properties': <Object?>[
            <String, Object?>{'key': 'surface', 'type': 'string'},
          ],
        },
      ],
      'screens': <Object?>[],
      'flags': <Object?>[],
    });
  });

  test('a failing call is printed with its command and output, its event is '
      'left out of the lock, and the run is incomplete', () async {
    final StringBuffer out = StringBuffer();

    final int code = await runAnalyticsSync(
      tmp.path,
      host: kFixtureHost,
      runner: _Runner(failEvent: 'deck_created'),
      out: out,
    );

    expect(code, 1);
    expect(
      out.toString(),
      'Events PostHog has seen that the catalogue lacks:\n'
      '  legacy_event\n'
      '\n'
      '---------------- failed ----------------\n'
      'posthog-cli api call event-definition-update $_deckCreated\n'
      'Error: boom\n'
      'ANALYTICS SYNC INCOMPLETE  (3/4 calls, 0 not seen yet, 1 events '
      'frozen)\n',
    );
    expect(frozenEventIds(), <String>['card_created']);
  });

  test('calls PostHog has not seen are listed sorted by name, counted apart '
      'from failures, and do not make the run fail', () async {
    final StringBuffer out = StringBuffer();

    final int code = await runAnalyticsSync(
      tmp.path,
      host: kFixtureHost,
      runner: _Runner(unseen: <String>{'tag_count', 'surface'}),
      out: out,
    );

    expect(code, 0);
    expect(
      out.toString(),
      'Events PostHog has seen that the catalogue lacks:\n'
      '  legacy_event\n'
      'Not seen by PostHog yet (synced and frozen once first captured):\n'
      '  surface\n'
      '  tag_count\n'
      'ANALYTICS SYNC DONE  (2/4 calls, 2 not seen yet, 2 events frozen)\n',
    );
  });

  test(
    'reads the catalogue and the frozen lock through the injected HostFiles',
    () async {
      final _RecordingFiles files = _RecordingFiles();

      await runAnalyticsSync(
        tmp.path,
        host: kFixtureHost,
        runner: _Runner(),
        out: StringBuffer(),
        files: files,
      );

      expect(
        files.paths,
        containsAll(<String>[
          p.join(tmp.path, kFixtureHost.analytics!.catalogue),
          p.join(tmp.path, kFixtureHost.analytics!.frozen),
        ]),
      );
    },
  );

  test(
    'loads tooling.yaml through the injected HostFiles when no host is given',
    () async {
      final _RecordingFiles files = _RecordingFiles();

      final int code = await runAnalyticsSync(
        tmp.path,
        runner: _Runner(),
        out: StringBuffer(),
        files: files,
      );

      expect(code, 1);
      expect(files.paths, contains(p.join(tmp.path, 'tooling.yaml')));
    },
  );
}
