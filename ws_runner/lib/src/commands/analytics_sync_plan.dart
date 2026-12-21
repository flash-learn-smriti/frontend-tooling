import 'dart:convert';

const Map<String, String> _posthogTypes = <String, String>{
  'string': 'String',
  'numeric': 'Numeric',
  'boolean': 'Boolean',
};

final RegExp _listedEvent = RegExp('^- `([^`]+)`', multiLine: true);

/// One `posthog-cli api call <tool> <json>` invocation.
class PosthogCall {
  const PosthogCall(this.tool, this.input, {this.event});

  final String tool;
  final Map<String, Object?> input;

  /// The catalogue event this call syncs, for an event-definition update.
  final String? event;

  List<String> get arguments => <String>[
    'api',
    'call',
    tool,
    jsonEncode(input),
  ];

  @override
  String toString() => 'posthog-cli api call $tool ${jsonEncode(input)}';
}

/// The PostHog calls that push the catalogue, and the frozen lock they grow.
class AnalyticsSyncPlan {
  AnalyticsSyncPlan._(this._catalogue, this._frozen, this.calls);

  factory AnalyticsSyncPlan.from({
    required Map<String, Object?> catalogue,
    required Map<String, Object?> frozen,
  }) {
    final List<Map<String, Object?>> events = _entries(catalogue, 'events');
    final Map<String, Map<String, Object?>> properties =
        <String, Map<String, Object?>>{
          for (final Map<String, Object?> event in events)
            for (final Map<String, Object?> property in _entries(
              event,
              'properties',
            ))
              '${property['key']}': property,
        };
    return AnalyticsSyncPlan._(catalogue, frozen, <PosthogCall>[
      for (final Map<String, Object?> event in events)
        PosthogCall('event-definition-update', <String, Object?>{
          'eventName': event['id'],
          'data': <String, Object?>{
            'description': event['description'],
            'tags': <String>['${event['owner']}'],
            'verified': true,
          },
        }, event: '${event['id']}'),
      for (final String key in properties.keys.toList()..sort())
        PosthogCall('property-definition-update', <String, Object?>{
          'propertyName': key,
          'data': <String, Object?>{
            'description': properties[key]!['description'],
            if (_posthogTypes[properties[key]!['type']] case final String type)
              'property_type': type,
          },
        }),
    ]);
  }

  final Map<String, Object?> _catalogue;
  final Map<String, Object?> _frozen;
  final List<PosthogCall> calls;

  /// The old lock plus every event in [syncedEvents] and every catalogue
  /// screen and flag; nothing already frozen is dropped.
  Map<String, Object?> nextLock({required Set<String> syncedEvents}) {
    final Map<String, Map<String, Object?>> events =
        <String, Map<String, Object?>>{
          for (final Map<String, Object?> e in _entries(_frozen, 'events'))
            '${e['id']}': e,
        };
    for (final Map<String, Object?> event in _entries(_catalogue, 'events')) {
      final String id = '${event['id']}';
      if (!syncedEvents.contains(id)) {
        continue;
      }
      final List<Map<String, Object?>> kept = events[id] == null
          ? <Map<String, Object?>>[]
          : _entries(events[id]!, 'properties');
      final Set<String> keys = <String>{
        for (final Map<String, Object?> k in kept) '${k['key']}',
      };
      events[id] = <String, Object?>{
        'id': id,
        'properties': <Object?>[
          ...kept,
          for (final Map<String, Object?> property in _entries(
            event,
            'properties',
          ))
            if (!keys.contains('${property['key']}'))
              <String, Object?>{
                'key': property['key'],
                'type': property['type'],
              },
        ],
      };
    }
    return <String, Object?>{
      'events': _sorted(events.values),
      'screens': _ids(<Object?>{
        for (final Map<String, Object?> s in <Map<String, Object?>>[
          ..._entries(_frozen, 'screens'),
          ..._entries(_catalogue, 'screens'),
        ])
          s['id'],
      }),
      'flags': _ids(<Object?>{
        for (final Map<String, Object?> f in <Map<String, Object?>>[
          ..._entries(_frozen, 'flags'),
          ..._entries(_catalogue, 'flags'),
        ])
          f['id'],
      }),
    };
  }

  /// The events in a `read-data-schema` events listing that the catalogue
  /// lacks, leaving out PostHog's own (`$…`, `All events`, `Application …`).
  List<String> unknownEvents(String listing) {
    String text = listing.trim();
    if (text.startsWith('"')) {
      try {
        text = jsonDecode(text) as String;
      } on FormatException {
        text = listing;
      }
    }
    final Set<String> known = <String>{
      for (final Map<String, Object?> e in _entries(_catalogue, 'events'))
        '${e['id']}',
    };
    return <String>[
      for (final RegExpMatch m in _listedEvent.allMatches(text))
        if (!known.contains(m[1]) &&
            !m[1]!.startsWith(r'$') &&
            m[1] != 'All events' &&
            !m[1]!.startsWith('Application '))
          m[1]!,
    ]..sort();
  }

  static List<Map<String, Object?>> _entries(
    Map<String, Object?> json,
    String key,
  ) => <Map<String, Object?>>[
    for (final Object? e in (json[key] as List<Object?>?) ?? <Object?>[])
      if (e is Map<String, Object?>) e,
  ];

  static List<Object?> _sorted(Iterable<Map<String, Object?>> entries) =>
      entries.toList()..sort(
        (Map<String, Object?> a, Map<String, Object?> b) =>
            '${a['id']}'.compareTo('${b['id']}'),
      );

  static List<Object?> _ids(Set<Object?> ids) => <Object?>[
    for (final String id in ids.map((Object? i) => '$i').toList()..sort())
      <String, Object?>{'id': id},
  ];
}
