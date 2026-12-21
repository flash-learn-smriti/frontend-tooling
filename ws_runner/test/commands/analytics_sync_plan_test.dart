import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import '../support/fixture_host.dart';

const Map<String, Object?> _kCatalogue = <String, Object?>{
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
        <String, Object?>{
          'key': 'variant_types',
          'type': 'list',
          'description': 'Variant types on the card.',
        },
      ],
    },
    <String, Object?>{
      'id': 'deck_created',
      'owner': 'feature_deck',
      'description': 'A deck was created.',
      'properties': <Object?>[
        <String, Object?>{
          'key': 'tag_count',
          'type': 'numeric',
          'description': 'Tags on the card.',
        },
        <String, Object?>{
          'key': 'surface',
          'type': 'string',
          'description': 'Where the deck was created.',
        },
        <String, Object?>{
          'key': 'shared',
          'type': 'boolean',
          'description': 'Whether the deck is shared.',
        },
      ],
    },
  ],
  'screens': <Object?>[
    <String, Object?>{'id': 'deck_form_dialog', 'owner': 'feature_deck'},
  ],
  'flags': <Object?>[
    <String, Object?>{
      'id': 'new_welcome',
      'owner': 'feature_welcome',
      'default': false,
      'description': 'The new welcome flow.',
    },
  ],
};

const Map<String, Object?> _kOldLock = <String, Object?>{
  'events': <Object?>[
    <String, Object?>{
      'id': 'retired_event',
      'properties': <Object?>[
        <String, Object?>{'key': 'old_key', 'type': 'string'},
      ],
    },
  ],
  'screens': <Object?>[
    <String, Object?>{'id': 'retired_screen'},
  ],
  'flags': <Object?>[],
};

const String _kListing =
    r'"events:\n- `All events` - All events.\n- `$screen` - Screen.\n'
    r'- `card_created`\n- `Application Opened`\n- `legacy_event` '
    r'(not seen in the last 30 days)\n- `deck_created`\n"';

class _FakeRunner implements ProcessRunner {
  _FakeRunner({this.unseen = const <String>{}});

  final Set<String> unseen;
  final List<List<String>> calls = <List<String>>[];
  final List<Map<String, String>?> environments = <Map<String, String>?>[];

  @override
  Future<ProcessOutput> run(
    String executable,
    List<String> arguments, {
    required String workingDirectory,
    Map<String, String>? environment,
  }) async {
    calls.add(<String>[executable, ...arguments]);
    environments.add(environment);
    if (arguments.contains('read-data-schema')) {
      return const ProcessOutput(0, _kListing);
    }
    for (final String name in unseen) {
      if (arguments.last.contains('"$name"')) {
        return ProcessOutput(1, 'Error: Event definition not found: $name');
      }
    }
    return const ProcessOutput(0, '{}');
  }
}

Map<String, Object?> _input(PosthogCall call) => call.input;

void main() {
  final AnalyticsSyncPlan plan = AnalyticsSyncPlan.from(
    catalogue: _kCatalogue,
    frozen: _kOldLock,
  );

  test('plans one event-definition-update per event with its description, '
      'owner tag and verified (A17)', () {
    final List<PosthogCall> events = plan.calls
        .where((PosthogCall c) => c.tool == 'event-definition-update')
        .toList();

    expect(events.map(_input), <Map<String, Object?>>[
      <String, Object?>{
        'eventName': 'card_created',
        'data': <String, Object?>{
          'description': 'A card was created.',
          'tags': <String>['feature_card'],
          'verified': true,
        },
      },
      <String, Object?>{
        'eventName': 'deck_created',
        'data': <String, Object?>{
          'description': 'A deck was created.',
          'tags': <String>['feature_deck'],
          'verified': true,
        },
      },
    ], reason: 'A17');
  });

  // lint-allow: smriti/test-name — the name lists the value types the property definitions cover, with the list case
  test('plans one property-definition-update per key with String, Numeric or '
      'Boolean and no type for a list (A17)', () {
    final List<PosthogCall> properties = plan.calls
        .where((PosthogCall c) => c.tool == 'property-definition-update')
        .toList();

    expect(properties.map(_input), <Map<String, Object?>>[
      <String, Object?>{
        'propertyName': 'shared',
        'data': <String, Object?>{
          'description': 'Whether the deck is shared.',
          'property_type': 'Boolean',
        },
      },
      <String, Object?>{
        'propertyName': 'surface',
        'data': <String, Object?>{
          'description': 'Where the deck was created.',
          'property_type': 'String',
        },
      },
      <String, Object?>{
        'propertyName': 'tag_count',
        'data': <String, Object?>{
          'description': 'Tags on the card.',
          'property_type': 'Numeric',
        },
      },
      <String, Object?>{
        'propertyName': 'variant_types',
        'data': <String, Object?>{'description': 'Variant types on the card.'},
      },
    ], reason: 'A17');
  });

  test('never plans a delete, a hide or a feature-flag call (A17)', () {
    expect(plan.calls.map((PosthogCall c) => c.tool).toSet(), <String>{
      'event-definition-update',
      'property-definition-update',
    }, reason: 'A17');
    for (final PosthogCall call in plan.calls) {
      expect(
        (call.input['data']! as Map<String, Object?>).containsKey('hidden'),
        isFalse,
        reason: 'A17',
      );
    }
  });

  // lint-allow: smriti/test-name — the name lists every kind of entry the frozen lock holds
  test('the frozen lock after a sync holds every synced event, property, '
      'screen and flag without descriptions (A17)', () {
    final Map<String, Object?> lock = plan.nextLock(
      syncedEvents: <String>{'card_created', 'deck_created'},
    );

    expect(lock, <String, Object?>{
      'events': <Object?>[
        <String, Object?>{
          'id': 'card_created',
          'properties': <Object?>[
            <String, Object?>{'key': 'tag_count', 'type': 'numeric'},
            <String, Object?>{'key': 'variant_types', 'type': 'list'},
          ],
        },
        <String, Object?>{
          'id': 'deck_created',
          'properties': <Object?>[
            <String, Object?>{'key': 'tag_count', 'type': 'numeric'},
            <String, Object?>{'key': 'surface', 'type': 'string'},
            <String, Object?>{'key': 'shared', 'type': 'boolean'},
          ],
        },
        <String, Object?>{
          'id': 'retired_event',
          'properties': <Object?>[
            <String, Object?>{'key': 'old_key', 'type': 'string'},
          ],
        },
      ],
      'screens': <Object?>[
        <String, Object?>{'id': 'deck_form_dialog'},
        <String, Object?>{'id': 'retired_screen'},
      ],
      'flags': <Object?>[
        <String, Object?>{'id': 'new_welcome'},
      ],
    }, reason: 'A17');
  });

  group('runAnalyticsSync', () {
    late Directory tmp;
    late File lockFile;

    setUp(() {
      tmp = Directory.systemTemp.createTempSync('ws_analytics_sync_');
      File(p.join(tmp.path, kFixtureHost.analytics!.catalogue))
        ..createSync(recursive: true)
        ..writeAsStringSync(jsonEncode(_kCatalogue));
      lockFile = File(p.join(tmp.path, kFixtureHost.analytics!.frozen))
        ..createSync(recursive: true)
        ..writeAsStringSync(jsonEncode(_kOldLock));
    });
    tearDown(() => tmp.deleteSync(recursive: true));

    test(
      'a dry run prints the planned calls and writes no file (A17)',
      () async {
        final _FakeRunner runner = _FakeRunner();
        final StringBuffer out = StringBuffer();

        final int code = await runAnalyticsSync(
          tmp.path,
          host: kFixtureHost,
          runner: runner,
          out: out,
          dryRun: true,
        );

        expect(code, 0, reason: 'A17');
        expect(
          out.toString(),
          contains('posthog-cli api call event-definition-update'),
          reason: 'A17',
        );
        expect(
          runner.calls.where((List<String> c) => c.first == 'posthog-cli'),
          isEmpty,
          reason: 'A17',
        );
        expect(
          lockFile.readAsStringSync(),
          jsonEncode(_kOldLock),
          reason: 'A17',
        );
      },
    );

    test('a first sync with no lock runs no frozen check and writes the '
        'lock', () async {
      lockFile.deleteSync();
      final _FakeRunner runner = _FakeRunner();

      final int code = await runAnalyticsSync(
        tmp.path,
        host: kFixtureHost,
        runner: runner,
        out: StringBuffer(),
      );

      expect(code, 0);
      expect(
        runner.calls.where((List<String> c) => c.first == 'flutter'),
        isEmpty,
      );
      expect(lockFile.existsSync(), isTrue);
    });

    test('a definition PostHog has not seen yet is reported, left out of the '
        'lock, and fails nothing', () async {
      final StringBuffer out = StringBuffer();

      final int code = await runAnalyticsSync(
        tmp.path,
        host: kFixtureHost,
        runner: _FakeRunner(unseen: <String>{'deck_created'}),
        out: out,
      );

      expect(code, 0);
      expect(out.toString(), contains('Not seen by PostHog yet'));
      expect(out.toString(), contains('deck_created'));
      final Map<String, Object?> lock =
          jsonDecode(lockFile.readAsStringSync()) as Map<String, Object?>;
      expect(
        (lock['events']! as List<Object?>).map(
          (Object? e) => (e! as Map<String, Object?>)['id'],
        ),
        <String>['card_created', 'retired_event'],
      );
    });

    test('events PostHog has seen that the catalogue lacks are reported '
        '(A17)', () async {
      final StringBuffer out = StringBuffer();

      await runAnalyticsSync(
        tmp.path,
        host: kFixtureHost,
        runner: _FakeRunner(),
        out: out,
      );

      expect(out.toString(), contains('legacy_event'), reason: 'A17');
      expect(out.toString(), isNot(contains('All events')), reason: 'A17');
      expect(out.toString(), isNot(contains(r'$screen')), reason: 'A17');
    });

    test('an entry already frozen but missing from the catalogue stays in the '
        'lock (A17)', () async {
      await runAnalyticsSync(
        tmp.path,
        host: kFixtureHost,
        runner: _FakeRunner(),
        out: StringBuffer(),
      );

      final Map<String, Object?> lock =
          jsonDecode(lockFile.readAsStringSync()) as Map<String, Object?>;
      expect(
        (lock['events']! as List<Object?>).map(
          (Object? e) => (e! as Map<String, Object?>)['id'],
        ),
        <String>['card_created', 'deck_created', 'retired_event'],
        reason: 'A17',
      );
      expect(
        (lock['screens']! as List<Object?>).map(
          (Object? e) => (e! as Map<String, Object?>)['id'],
        ),
        <String>['deck_form_dialog', 'retired_screen'],
        reason: 'A17',
      );
    });
  });
}
