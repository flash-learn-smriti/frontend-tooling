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

  test('skips abstract and sealed intents, private and misnamed intents', () {
    expect(
      run(<String, String>{
        '$dir/a.dart':
            'abstract class AIntent extends Intent {}\n'
            'sealed class BIntent extends Intent {}\n'
            'class _CIntent extends Intent {}\n'
            'class DThing extends Intent {}\n',
      }),
      isEmpty,
    );
  });

  test('an action without type arguments binds nothing', () {
    expect(
      run(<String, String>{
        '$dir/a.dart':
            'class QIntent extends Intent {}\n'
            'class QAction extends Action {}\n',
      }),
      <Matcher>[startsWith('$dir/a.dart:1 no Action binds QIntent')],
    );
  });

  test('a record type argument binds nothing', () {
    expect(
      run(<String, String>{
        '$dir/a.dart':
            'class RIntent extends Intent {}\n'
            'class RAction extends Action<(int, int)> {}\n',
      }),
      <Matcher>[startsWith('$dir/a.dart:1 no Action binds RIntent')],
    );
  });

  test('a private action still binds but is not checked for its name', () {
    expect(
      run(<String, String>{
        'apps/smriti/lib/x.dart':
            'class _HAction extends Action<HIntent> {}\n'
            'class HIntent extends Intent {}\n',
      }),
      isEmpty,
    );
  });

  test('an intent outside app and package lib is not reported', () {
    expect(
      run(<String, String>{
        'packages/a/test/t_test.dart': 'class TIntent extends Intent {}\n',
      }),
      isEmpty,
    );
  });

  group('pins', () {
    test('a later same-named intent takes over and keeps first position', () {
      expect(
        run(<String, String>{
          '$dir/a.dart':
              'class AIntent extends Intent {}\nclass BIntent extends Intent {}\n'
              'class CIntent extends Intent {}\n',
          '$dir/b.dart': 'class ZIntent extends Intent {}\nclass AIntent extends Intent {}\n',
          '$dir/c.dart': 'class CAction extends Action<CIntent> {}\n',
        }),
        <Matcher>[
          startsWith('$dir/a.dart:2 no Action binds BIntent'),
          startsWith('$dir/b.dart:1 no Action binds ZIntent'),
          startsWith('$dir/b.dart:2 no Action binds AIntent'),
        ],
      );
    });

    test(
      'violations of one file keep action issues before unbound intents',
      () {
        expect(
          run(<String, String>{
            'apps/smriti/lib/x.dart':
                'class OneIntent extends Intent {}\n'
                'class Y extends Action<OneIntent> {}\n'
                'class TwoIntent extends Intent {}\n'
                'class W extends ContextAction<TwoIntent> {}\n'
                'class ThreeIntent extends Intent {}\n',
          }),
          <Matcher>[
            startsWith('apps/smriti/lib/x.dart:2 Y is an Action; name it'),
            startsWith('apps/smriti/lib/x.dart:2 Y is an Action; move it'),
            startsWith('apps/smriti/lib/x.dart:4 W is an Action; name it'),
            startsWith('apps/smriti/lib/x.dart:4 W is an Action; move it'),
            startsWith('apps/smriti/lib/x.dart:5 no Action binds ThreeIntent'),
          ],
        );
      },
    );

    test(
      'a parent written with a prefix, comments or newlines still counts',
      () {
        expect(
          run(<String, String>{
            '$dir/a.dart':
                'class AIntent extends /* x */ w.Intent {}\n'
                'class BIntent extends\n  // c\n  Intent {}\n'
                'class CIntent extends w . Intent {}\n'
                'class DAction extends p.Action<AIntent> {}\n',
          }),
          <Matcher>[
            startsWith('$dir/a.dart:2 no Action binds BIntent'),
            startsWith('$dir/a.dart:5 no Action binds CIntent'),
          ],
        );
      },
    );

    test('an action in another file binds, a mention in text does not', () {
      expect(
        run(<String, String>{
          '$dir/a.dart': 'class AIntent extends Intent {}\n',
          '$dir/b.dart': '// class XAction extends Action<AIntent> {}\n',
        }),
        <Matcher>[startsWith('$dir/a.dart:1 no Action binds AIntent')],
      );
    });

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
