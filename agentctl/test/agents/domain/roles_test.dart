import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:test/test.dart';

Map<String, Object?> _properties(Map<String, Object?>? schema) =>
    (schema?['properties'] as Map<String, Object?>?) ??
    const <String, Object?>{};

void main() {
  group('roles', () {
    test('the plan-amender is a read-only Opus medium role with the '
        "planner's lessons and 40 turns (A19)", () {
      final Role? role = roles['plan-amender'];

      expect(role?.model, 'opus');
      expect(role?.effort, 'medium');
      expect(role?.writes, isFalse);
      expect(role?.lessons, 'planner');
      expect(role?.maxTurns, 40);
      expect(role?.tools, <String>['Bash', 'Read', 'Glob', 'Grep']);
    });

    test("the plan-amender's schema requires status, summary and edits "
        '(A19)', () {
      final Map<String, Object?>? schema = roles['plan-amender']?.schema;

      expect(
        schema?['required'],
        orderedEquals(<dynamic>['status', 'summary', 'edits']),
      );
      expect(
        _properties(schema).keys,
        orderedEquals(<dynamic>['status', 'summary', 'edits']),
      );
    });

    test("the plan-amender's status is amended or cannot_amend and each "
        'edit is a path and a content (A19)', () {
      final Map<String, Object?> properties = _properties(
        roles['plan-amender']?.schema,
      );
      final Map<String, Object?>? status =
          properties['status'] as Map<String, Object?>?;
      final Map<String, Object?>? edits =
          properties['edits'] as Map<String, Object?>?;
      final Map<String, Object?>? item =
          edits?['items'] as Map<String, Object?>?;

      expect(
        status?['enum'],
        orderedEquals(<dynamic>['amended', 'cannot_amend']),
      );
      expect(edits?['type'], 'array');
      expect(item?['required'], orderedEquals(<dynamic>['path', 'content']));
      expect(
        _properties(item).keys,
        orderedEquals(<dynamic>['path', 'content']),
      );
    });

    test('the prober is a writing ladder role on the implementer lessons, '
        'schema and write tools (#904)', () {
      final Role? prober = roles['prober'];
      final Role? implementer = roles['implementer'];

      expect(prober, isNotNull);
      expect(prober?.model, isNull);
      expect(prober?.onLadder, isTrue);
      expect(prober?.writes, isTrue);
      expect(prober?.lessons, 'implementer');
      expect(prober?.schema, equals(implementer?.schema));
      expect(
        prober?.tools,
        orderedEquals(<String>[
          'Bash',
          'Read',
          'Edit',
          'Write',
          'Glob',
          'Grep',
        ]),
      );
    });

    test('the lesson-scribe schema requires checkable as a yes/no enum', () {
      final Map<String, Object?>? schema = roles['lesson-scribe']?.schema;
      final Map<String, Object?>? entries =
          _properties(schema)['entries'] as Map<String, Object?>?;
      final Map<String, Object?>? item =
          entries?['items'] as Map<String, Object?>?;
      final Map<String, Object?>? checkable =
          _properties(item)['checkable'] as Map<String, Object?>?;

      expect(item?['required'], contains('checkable'));
      expect(checkable?['enum'], orderedEquals(<dynamic>['yes', 'no']));
    });

    for (final String name in <String>['spec-reviewer', 'quality-reviewer']) {
      test('the $name finding schema has a string rule that is required '
          '(#920)', () {
        final Map<String, Object?>? schema = roles[name]?.schema;
        final Map<String, Object?>? item =
            (_properties(schema)['findings'] as Map<String, Object?>?)?['items']
                as Map<String, Object?>?;

        expect(
          _properties(item).containsKey('title'),
          isTrue,
          reason: 'the title property is the comparison point',
        );
        expect(_properties(item)['rule'], <String, Object?>{
          'type': 'string',
          'pattern': r'^(judgment|smriti/[a-z0-9-]+)$',
        });
        expect(item?['required'], contains('rule'));
      });
    }
  });
}
