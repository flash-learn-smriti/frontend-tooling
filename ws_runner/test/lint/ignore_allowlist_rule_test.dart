import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

void main() {
  const String path = 'packages/foo/lib/a.dart';

  List<String> run(String source) => <String>[
    for (final LintViolation v in LintEngine(<LintRule>[
      IgnoreAllowlistRule(allowed: <String>{'ok_rule'}),
    ]).run(<String, String>{path: source}))
      '${v.line} ${v.message.split(';').first}',
  ];

  test('flags each diagnostic not on the allowlist', () {
    expect(
      run(
        '// ignore_for_file: ok_rule, bad_one\n'
        'int f() => 1; // ignore: bad_two\n',
      ),
      <String>[
        '1 `bad_one` is not on the ignore allowlist',
        '2 `bad_two` is not on the ignore allowlist',
      ],
    );
  });

  test('passes allowlisted names and ignores strings and prose', () {
    expect(
      run(
        '// ignore: ok_rule\n'
        "const String s = '// ignore: bad';\n",
      ),
      isEmpty,
    );
  });

  test('the shipped allowlist never silences every lint at once', () {
    expect(ignoreAllowlist, isNot(contains('type=lint')));
  });
}
