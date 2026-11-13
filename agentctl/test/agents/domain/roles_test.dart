import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:test/test.dart';

Map<String, Object?> _properties(Map<String, Object?>? schema) =>
    (schema?['properties'] as Map<String, Object?>?) ?? const {};

void main() {
  group('roles', () {
    test('the plan-amender is a read-only Opus medium role with the '
        "planner's lessons and 40 turns (A19)", () {
      final role = roles['plan-amender'];

      expect(role?.model, 'opus');
      expect(role?.effort, 'medium');
      expect(role?.writes, isFalse);
      expect(role?.lessons, 'planner');
      expect(role?.maxTurns, 40);
      expect(role?.tools, ['Bash', 'Read', 'Glob', 'Grep']);
    });

    test("the plan-amender's schema requires status, summary and edits "
        '(A19)', () {
      final schema = roles['plan-amender']?.schema;

      expect(
        schema?['required'],
        unorderedEquals(['status', 'summary', 'edits']),
      );
      expect(
        _properties(schema).keys,
        unorderedEquals(['status', 'summary', 'edits']),
      );
    });

    test("the plan-amender's status is amended or cannot_amend and each "
        'edit is a path and a content (A19)', () {
      final properties = _properties(roles['plan-amender']?.schema);
      final status = properties['status'] as Map<String, Object?>?;
      final edits = properties['edits'] as Map<String, Object?>?;
      final item = edits?['items'] as Map<String, Object?>?;

      expect(status?['enum'], unorderedEquals(['amended', 'cannot_amend']));
      expect(edits?['type'], 'array');
      expect(item?['required'], unorderedEquals(['path', 'content']));
      expect(_properties(item).keys, unorderedEquals(['path', 'content']));
    });
  });
}
