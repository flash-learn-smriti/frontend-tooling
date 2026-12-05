import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  test('flags find.byType of a denied type with its replacement', () {
    expect(
      violationMessages(
        FinderDenylistRule(<String, String>{'Skeletonizer': 'use X'}),
        'void f() {\n  find.byType(Skeletonizer);\n}\n',
      ),
      <String>['2 find.byType(Skeletonizer); use X'],
    );
  });

  test('allows other types and the default list starts with Skeletonizer', () {
    expect(
      violationLines(FinderDenylistRule(), 'void f() { find.byType(Text); }\n'),
      isEmpty,
    );
    expect(finderDenylist.keys, <String>['Skeletonizer']);
  });
}
