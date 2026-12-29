import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/plan/domain/milestone.dart';
import 'package:test/test.dart';

const String _kPath = 'docs/milestones/app_settings.md';

String _note({
  required String features,
  String head = 'tags: [milestone]\nslug: app_settings\ntitle: App settings\nstart: 2026-10-01',
}) =>
    '---\n$head\nfeatures:\n$features---\n# App settings\n\n## Goal\n\nA settings page.\n';

String _feature(
  String topic, {
  String priority = 'P1',
  String steps = '[15, 25]',
  String dependsOn = '[]',
  String? issue,
}) =>
    '  - topic: $topic\n'
    '    title: Title of $topic\n'
    '${issue == null ? '' : '    issue: $issue\n'}'
    '    priority: $priority\n'
    '    steps: $steps\n'
    '    depends_on: $dependsOn\n'
    '    brief: |\n'
    '      Brief of $topic.\n';

MilestoneNote _parse(String features, {String? head}) => MilestoneNote.parse(
  _kPath,
  head == null
      ? _note(features: features)
      : _note(head: head, features: features),
);

Matcher _gateError(Pattern text) => throwsA(
  isA<GateError>().having(
    (GateError e) => e.message,
    'message',
    contains(text),
  ),
);

DateTime _d(int month, int day) => DateTime.utc(2026, month, day);

void main() {
  group('MilestoneNote.parse', () {
    test('parses slug, title, start and every feature field', () {
      final MilestoneNote note = _parse(
        _feature('a', issue: '163') +
            _feature(
              'b',
              priority: 'P0',
              steps: '[3, 8]',
              dependsOn: "[a, '#12']",
            ),
      );
      expect(note.path, _kPath);
      expect(note.slug, 'app_settings');
      expect(note.title, 'App settings');
      expect(note.start, _d(10, 1));
      expect(note.features, hasLength(2));
      final MilestoneFeature a = note.features[0];
      expect(a.topic, 'a');
      expect(a.title, 'Title of a');
      expect(a.issue, 163);
      expect(a.priority, 'P1');
      expect(a.minSteps, 15);
      expect(a.maxSteps, 25);
      expect(a.dependsOn, isEmpty);
      expect(a.brief.trim(), 'Brief of a.');
      final MilestoneFeature b = note.features[1];
      expect(b.issue, isNull);
      expect(b.priority, 'P0');
      expect((b.minSteps, b.maxSteps), (3, 8));
      expect(b.dependsOn, <String>['a', '#12']);
    });

    test('rejects a date that DateTime would normalize', () {
      expect(
        () => _parse(
          _feature('a'),
          head: 'tags: [milestone]\nslug: app_settings\ntitle: App settings\nstart: 2026-02-30',
        ),
        _gateError('start "2026-02-30" is not a YYYY-MM-DD date'),
      );
    });

    test('rejects a dependency cycle (A22)', () {
      expect(
        () => _parse(
          _feature('a', dependsOn: '[b]') + _feature('b', dependsOn: '[a]'),
        ),
        _gateError('dependency cycle: a → b → a'),
      );
    });

    test('rejects a depends_on topic that is not in the note', () {
      expect(
        () => _parse(_feature('a', dependsOn: '[ghost]')),
        _gateError('ghost'),
      );
    });

    test('rejects a priority outside P0 to P2 and steps that are not a min-max pair', () {
      for (final String bad in <String>[
        _feature('a', priority: 'P3'),
        _feature('a', steps: '[25, 15]'),
        _feature('a', steps: '[0, 5]'),
        _feature('a', steps: '[5]'),
        _feature('a', steps: '20'),
      ]) {
        expect(() => _parse(bad), throwsA(isA<GateError>()), reason: bad);
      }
    });

    test('lists every problem in one error that starts with the path', () {
      expect(
        () => _parse(
          _feature('a', priority: 'P9') + _feature('a', steps: '[9, 1]'),
          head: 'tags: [note]\ntitle: App settings',
        ),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            allOf(
              startsWith('$_kPath: '),
              contains('slug'),
              contains('start'),
              contains('milestone'),
              contains('P9'),
              contains('steps'),
              contains('unique'),
            ),
          ),
        ),
      );
    });

    test('reports a note with no frontmatter and every field it lacks', () {
      expect(
        () => MilestoneNote.parse(_kPath, '# no frontmatter\n'),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            '$_kPath: missing YAML frontmatter; tags must include "milestone"; '
                'the note is missing "slug"; the note is missing "title"; '
                'the note is missing "start"; features must be a non-empty list',
          ),
        ),
      );
    });

    test('reports frontmatter that is YAML but not a map', () {
      expect(
        () => MilestoneNote.parse(_kPath, '---\n- one\n- two\n---\n# x\n'),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            '$_kPath: frontmatter is not a map; tags must include "milestone"; '
                'the note is missing "slug"; the note is missing "title"; '
                'the note is missing "start"; features must be a non-empty list',
          ),
        ),
      );
    });

    test('reports frontmatter that is not valid YAML', () {
      expect(
        () => MilestoneNote.parse(_kPath, '---\nslug: [unclosed\n---\n'),
        _gateError('frontmatter YAML: '),
      );
    });

    test('accepts CRLF line endings', () {
      final MilestoneNote note = MilestoneNote.parse(
        _kPath,
        '---\r\ntags: [milestone]\r\nslug: s\r\ntitle: T\r\n'
        'start: 2026-10-01\r\nfeatures:\r\n'
        '  - topic: a\r\n    title: A\r\n    priority: P1\r\n'
        '    steps: [1, 2]\r\n    brief: b\r\n'
        '---\r\n# T\r\n',
      );
      expect(note.slug, 's');
      expect(note.start, _d(10, 1));
      expect(note.features.single.brief, 'b');
    });

    test('reports a feature that is not a map by its position', () {
      expect(
        () => _parse('  - just text\n'),
        _gateError('$_kPath: feature 1 is not a map'),
      );
    });

    test('reports a feature without a topic by its position', () {
      expect(
        () => _parse(
          '  - title: T\n    priority: P1\n    steps: [1, 2]\n    brief: b\n',
        ),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            '$_kPath: feature 1 is missing "topic"',
          ),
        ),
      );
    });

    test('names each missing priority, title and brief of a feature', () {
      expect(
        () => _parse('  - topic: a\n    steps: [1, 2]\n'),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            '$_kPath: feature a is missing "priority"; '
                'feature a is missing "title"; feature a is missing "brief"',
          ),
        ),
      );
    });

    test('reports an issue that is not a number', () {
      expect(
        () => _parse(_feature('a', issue: 'abc')),
        _gateError('$_kPath: feature a has issue "abc", not an issue number'),
      );
    });

    test('reports depends_on that is not a list', () {
      expect(
        () => _parse(_feature('a', dependsOn: 'b')),
        _gateError('$_kPath: feature a has depends_on that is not a list'),
      );
    });

    test(
      'names the feature and the bad value of a priority outside P0 to P2',
      () {
        expect(
          () => _parse(_feature('a', priority: 'P3')),
          _gateError('$_kPath: feature a has priority "P3", not P0 to P2'),
        );
      },
    );

    test('reports a steps value with the wrong length or a non-integer', () {
      for (final String steps in <String>['[1, 2, 3]', '[a, 2]']) {
        expect(
          () => _parse(_feature('a', steps: steps)),
          _gateError(
            '$_kPath: feature a needs steps: [min, max] with 0 < min <= max',
          ),
          reason: steps,
        );
      }
    });

    test('reports a repeated topic', () {
      expect(
        () => _parse(_feature('a') + _feature('a')),
        _gateError('$_kPath: topics must be unique: "a" repeats'),
      );
    });

    test('reports a feature that depends on itself as a cycle', () {
      expect(
        () => _parse(_feature('a', dependsOn: '[a]')),
        _gateError('$_kPath: dependency cycle: a → a'),
      );
    });

    test('reports a three-feature cycle from its first feature', () {
      expect(
        () => _parse(
          _feature('a', dependsOn: '[b]') +
              _feature('b', dependsOn: '[c]') +
              _feature('c', dependsOn: '[a]'),
        ),
        _gateError('$_kPath: dependency cycle: a → b → c → a'),
      );
    });

    test('accepts a shared dependency reached by two paths', () {
      final MilestoneNote note = _parse(
        _feature('a', dependsOn: '[b, c]') +
            _feature('b', dependsOn: '[d]') +
            _feature('c', dependsOn: '[d]') +
            _feature('d'),
      );
      expect(note.features.map((MilestoneFeature f) => f.topic), <String>[
        'a',
        'b',
        'c',
        'd',
      ]);
    });

    test('lists per-feature problems in order, then repeats, then steps', () {
      expect(
        () => _parse(
          _feature('a', priority: 'P3') + _feature('a', steps: '[9, 1]'),
        ),
        _gateError(
          '$_kPath: feature a has priority "P3", not P0 to P2; '
          'topics must be unique: "a" repeats; '
          'feature a needs steps: [min, max] with 0 < min <= max',
        ),
      );
    });

    test('reads a start with a time after the date as that date', () {
      final MilestoneNote note = _parse(
        _feature('a'),
        head: 'tags: [milestone]\nslug: s\ntitle: T\nstart: 2026-10-01 09:00',
      );
      expect(note.start, _d(10, 1));
    });

    test(
      'accepts 29 February in a leap year and rejects it in another year',
      () {
        final MilestoneNote leap = _parse(
          _feature('a'),
          head: 'tags: [milestone]\nslug: s\ntitle: T\nstart: 2028-02-29',
        );
        expect(leap.start, DateTime.utc(2028, 2, 29));
        expect(
          () => _parse(
            _feature('a'),
            head: 'tags: [milestone]\nslug: s\ntitle: T\nstart: 2027-02-29',
          ),
          _gateError('start "2027-02-29" is not a YYYY-MM-DD date'),
        );
      },
    );

    test('rejects a start whose month is not two digits', () {
      expect(
        () => _parse(
          _feature('a'),
          head: 'tags: [milestone]\nslug: s\ntitle: T\nstart: 2026-1-01',
        ),
        _gateError('start "2026-1-01" is not a YYYY-MM-DD date'),
      );
    });

    test('accepts a one-step feature where min and max are equal', () {
      final MilestoneNote note = _parse(_feature('a', steps: '[1, 1]'));
      expect(
        (note.features.single.minSteps, note.features.single.maxSteps),
        (1, 1),
      );
    });
  });

  group('sizes and days', () {
    test('sizes 15 to 25 steps as L and 3 days at 10 steps per day (A42)', () {
      final ScheduledFeature s = schedule(
        _parse(_feature('a')),
        stepsPerDay: 10,
      ).single;
      expect(s.size, 'L');
      expect(s.days, 3);
    });

    test('sizeFor maps 5, 10, 20, 40 and 41 steps to XS, S, M, L and XL', () {
      expect(<int>[5, 10, 20, 40, 41].map(sizeFor), <String>[
        'XS',
        'S',
        'M',
        'L',
        'XL',
      ]);
    });

    test('daysFor rounds up and is at least one', () {
      expect(daysFor(25, 10), 3);
      expect(daysFor(20, 10), 2);
      expect(daysFor(1, 10), 1);
    });

    test('sizeFor switches size at 6, 11 and 21 steps', () {
      expect(<int>[1, 6, 11, 21].map(sizeFor), <String>['XS', 'S', 'M', 'L']);
    });

    test('daysFor counts a zero-step feature as one day and rounds exact multiples', () {
      expect(daysFor(0, 10), 1);
      expect(daysFor(10, 10), 1);
      expect(daysFor(11, 10), 2);
    });
  });

  group('schedule', () {
    test(
      'schedules a dependent feature the day after its blocker ends (A43)',
      () {
        final List<ScheduledFeature> s = schedule(
          _parse(
            _feature('a', steps: '[10, 30]') +
                _feature('b', steps: '[5, 20]', dependsOn: '[a]'),
          ),
          stepsPerDay: 10,
        );
        expect(
          <String>[for (final ScheduledFeature f in s) f.feature.topic],
          <String>['a', 'b'],
        );
        expect((s[0].start, s[0].target), (_d(10, 1), _d(10, 3)));
        expect((s[1].start, s[1].target), (_d(10, 4), _d(10, 5)));
      },
    );

    test('orders independent features by priority, then note order', () {
      final List<ScheduledFeature> s = schedule(
        _parse(
          _feature('a', priority: 'P2') +
              _feature('b', priority: 'P0') +
              _feature('c', priority: 'P2') +
              _feature('d', priority: 'P0', dependsOn: '[c]'),
        ),
        stepsPerDay: 10,
      );
      expect(
        <String>[for (final ScheduledFeature f in s) f.feature.topic],
        <String>['b', 'a', 'c', 'd'],
      );
    });

    test('a cross-milestone issue dependency does not move the schedule', () {
      final List<ScheduledFeature> s = schedule(
        _parse(_feature('a', dependsOn: "['#12']")),
        stepsPerDay: 10,
      );
      expect(s.single.start, _d(10, 1));
    });

    test('a blocked feature waits even when its priority is higher', () {
      final List<ScheduledFeature> s = schedule(
        _parse(
          _feature('a', priority: 'P2') +
              _feature('b', priority: 'P0', dependsOn: '[a]') +
              _feature('c'),
        ),
        stepsPerDay: 10,
      );
      expect(
        <String>[for (final ScheduledFeature f in s) f.feature.topic],
        <String>['c', 'a', 'b'],
      );
    });
  });
}
