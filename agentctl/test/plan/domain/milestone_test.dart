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
  });
}
