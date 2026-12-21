import 'package:agentctl/src/plan/domain/amendment_rules.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';

const String _kPath = 'docs/specs/topic/chains/01-first/01-02-first.md';

Step _parse(String content) => Step.parse(_kPath, content);

String _base({String extra = ''}) => stepFile(id: '01-02', extra: extra);

// lint-allow: smriti/test-mirror — pins the scope-only half of amendment_rules.dart
void main() {
  final Step before = _parse(_base());

  bool scopeOnly(String after) => isScopeOnlyAmendment(before, _parse(after));

  test('an identical step is scope-only', () {
    expect(scopeOnly(_base()), isTrue);
  });

  test('new files: entries are scope-only', () {
    expect(
      scopeOnly(
        _base().replaceFirst(
          '[packages/demo/lib/demo.dart]',
          '[packages/demo/lib/demo.dart, packages/demo/lib/b.dart]',
        ),
      ),
      isTrue,
    );
  });

  test('a new test case in tests: is scope-only', () {
    expect(
      scopeOnly(_base().replaceFirst('"answers 42"', '"answers 42", "more"')),
      isTrue,
    );
  });

  test('a removes: block gained is scope-only, and grown further stays so', () {
    final Step withRemoves = _parse(
      _base(extra: 'removes:\n  tests: [a_test.dart]\n'),
    );
    expect(
      isScopeOnlyAmendment(
        before,
        _parse(_base(extra: 'removes:\n  tests: [a_test.dart]\n')),
      ),
      isTrue,
    );
    expect(
      isScopeOnlyAmendment(
        withRemoves,
        _parse(_base(extra: 'removes:\n  tests: [a_test.dart, b_test.dart]\n')),
      ),
      isTrue,
    );
  });

  test('dropping a files: entry is not scope-only', () {
    final Step two = _parse(
      _base().replaceFirst(
        '[packages/demo/lib/demo.dart]',
        '[packages/demo/lib/demo.dart, packages/demo/lib/b.dart]',
      ),
    );
    expect(isScopeOnlyAmendment(two, before), isFalse);
  });

  test('dropping a removes: entry is not scope-only', () {
    final Step two = _parse(
      _base(extra: 'removes:\n  tests: [a_test.dart, b_test.dart]\n'),
    );
    expect(
      isScopeOnlyAmendment(
        two,
        _parse(_base(extra: 'removes:\n  tests: [a_test.dart]\n')),
      ),
      isFalse,
    );
  });

  test('dropping a test case is not scope-only', () {
    final Step two = _parse(
      _base().replaceFirst('"answers 42"', '"answers 42", "more"'),
    );
    expect(isScopeOnlyAmendment(two, before), isFalse);
  });

  test('any body change is not scope-only', () {
    expect(
      scopeOnly(_base().replaceFirst('- A thing.', '- Another thing.')),
      isFalse,
    );
  });

  test(
    'a change to deps:, passes_at_red: or another key is not scope-only',
    () {
      expect(
        scopeOnly(_base(extra: 'deps:\n  add: ["collection:^1.19.0"]\n')),
        isFalse,
      );
      expect(
        scopeOnly(_base(extra: 'passes_at_red: ["answers 42"]\n')),
        isFalse,
      );
      expect(
        scopeOnly(_base().replaceFirst('title: Step 01-02', 'title: Other')),
        isFalse,
      );
    },
  );
}
