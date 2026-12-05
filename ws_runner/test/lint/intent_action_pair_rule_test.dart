import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

void main() {
  List<String> run(Map<String, String> sources) => <String>[
    for (final LintViolation v in LintEngine(<LintRule>[
      IntentActionPairRule(),
    ]).run(sources))
      '${v.path}:${v.line} ${v.message}',
  ];
  const String dir = 'packages/a/lib/src/presentation/interactions';

  test('passes an intent bound by an action, also from another package', () {
    expect(
      run(<String, String>{
        '$dir/go_back.dart':
            'class GoBackIntent extends Intent {}\n'
            'class GoBackAction extends Action<GoBackIntent> {}\n',
        'packages/b/lib/src/presentation/interactions/leave.dart':
            'class LeaveAction extends ContextAction<GoBackIntent> {}\n',
        '$dir/base.dart':
            'abstract class InteractableIntent extends Intent {}\n',
      }),
      isEmpty,
    );
  });

  test('flags an intent no action binds', () {
    expect(
      run(<String, String>{
        '$dir/open.dart': 'class OpenIntent extends InteractableIntent {}\n',
      }),
      <Matcher>[startsWith('$dir/open.dart:1 no Action binds OpenIntent')],
    );
  });

  test('flags a public action outside interactions/ or misnamed', () {
    expect(
      run(<String, String>{
        'apps/smriti/lib/app/x.dart':
            'class XIntent extends Intent {}\n'
            'class XAction extends Action<XIntent> {}\n'
            'class _Y extends Action<XIntent> {}\n',
        '$dir/z.dart': 'class Z extends ContextAction<XIntent> {}\n',
      }),
      <Matcher>[
        startsWith(
          'apps/smriti/lib/app/x.dart:2 XAction is an Action; move it',
        ),
        startsWith('$dir/z.dart:1 Z is an Action; name it'),
      ],
    );
  });

  group('pins', () {
    test('an unbound intent in a file with only an Intent is flagged', () {
      expect(
        run(<String, String>{
          '$dir/a.dart': 'class AIntent extends Intent {}\n',
          '$dir/n.dart': 'class N {}\n',
        }),
        <Matcher>[startsWith('$dir/a.dart:1 no Action binds AIntent')],
      );
    });

    test('a file with neither word reports nothing', () {
      expect(run(<String, String>{'$dir/n.dart': 'class N {}\n'}), isEmpty);
    });
  });

  group('mayReport gate (needs the new hook)', () {
    final IntentActionPairRule r = IntentActionPairRule();
    const String p = 'packages/a/lib/src/presentation/interactions/x.dart';
    test('true only when the source names Intent or Action', () {
      expect(r.mayReport(p, 'class A extends Intent {}'), isTrue);
      expect(r.mayReport(p, 'class A extends Action<B> {}'), isTrue);
      expect(r.mayReport(p, 'class N {}'), isFalse);
      expect(r.mayReport(p, 'intent action'), isFalse);
    });
  });
}
