import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  const String entity = 'packages/feature_a/lib/src/domain/entities/a.dart';

  test('applies to entities, DTOs, events and states', () {
    const FreezedModelsRule r = FreezedModelsRule();
    expect(r.appliesTo(entity), isTrue);
    expect(r.appliesTo('packages/a/lib/src/data/models/a_dto.dart'), isTrue);
    expect(
      r.appliesTo('packages/a/lib/src/presentation/bloc/a_bloc/events.dart'),
      isTrue,
    );
    expect(
      r.appliesTo('packages/a/lib/src/presentation/bloc/a_bloc/states.dart'),
      isTrue,
    );
    expect(
      r.appliesTo('packages/a/lib/src/presentation/widgets/a.dart'),
      isFalse,
    );
  });

  test('passes freezed sealed unions and abstract with-mixin classes', () {
    expect(
      violationLines(
        const FreezedModelsRule(),
        '@freezed\nsealed class A with _\$A {}\n'
        '@freezed\nabstract class B with _\$B {}\n'
        'enum C { c }\n',
        path: entity,
      ),
      isEmpty,
    );
  });

  test('flags a plain class and a freezed class without the mixin', () {
    expect(
      violationLines(
        const FreezedModelsRule(),
        'class A {}\n@freezed\nclass B {}\n',
        path: entity,
      ),
      <int>[1, 2],
    );
  });
}
