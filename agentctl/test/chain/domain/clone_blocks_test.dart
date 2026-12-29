import 'package:agentctl/src/chain/domain/clone_blocks.dart';
import 'package:test/test.dart';

const String _kA = 'packages/demo/test/a_test.dart';
const String _kB = 'packages/demo/test/b_test.dart';
const String _kC = 'packages/demo/test/c_test.dart';

const List<String> _kHelper = <String>[
  'int helper(List<int> values) {',
  '  final first = values.first;',
  '  final last = values.last;',
  '  final size = values.length;',
  '  final total = first + last;',
  '  final spread = last - first;',
  '  final mean = total ~/ size;',
  '  final scaled = mean * spread;',
  '  return scaled + total;',
  '}',
];

String _source(List<String> lines) => '${lines.join('\n')}\n';

Set<int> _all(String source) => <int>{
  for (int i = 1; i < source.split('\n').length; i++) i,
};

List<CloneBlock> _blocks(
  Map<String, String> sources, {
  Map<String, Set<int>>? added,
}) => cloneBlocks(
  sources: sources,
  added: added ?? <String, Set<int>>{_kB: _all(sources[_kB]!)},
  minLines: 8,
);

List<(String, int, String, int, int)> _spans(List<CloneBlock> blocks) =>
    <(String, int, String, int, int)>[
      for (final CloneBlock b in blocks)
        (b.file, b.line, b.otherFile, b.otherLine, b.lines),
    ];

void main() {
  final String helper = _source(_kHelper);

  test('a helper copied into a new file is one block', () {
    expect(
      _spans(_blocks(<String, String>{_kA: helper, _kB: helper})),
      <(String, int, String, int, int)>[(_kB, 1, _kA, 1, 10)],
    );
  });

  test('indentation, comments and blank lines do not hide a copy, and line is '
      'the raw line of the copy', () {
    final String copy = _source(<String>[
      '/*',
      ' header',
      '*/',
      '',
      for (final String line in _kHelper) ...<String>[
        '      ${line.trim()} // note',
        '',
        if (line.contains('size')) ...<String>['/* a', '   b */'],
      ],
    ]);
    expect(
      _spans(_blocks(<String, String>{_kA: helper, _kB: copy})),
      <(String, int, String, int, int)>[(_kB, 5, _kA, 1, 10)],
    );
  });

  test('an identifier renamed inside every 8-line window gives no block', () {
    final String copy = _source(<String>[
      for (int i = 0; i < _kHelper.length; i++)
        if (i == 4) '  final sum = first + last;' else _kHelper[i],
    ]);
    expect(_blocks(<String, String>{_kA: helper, _kB: copy}), isEmpty);
  });

  test('a 7-line copy is below minLines 8', () {
    final String copy = _source(_kHelper.sublist(0, 7));
    expect(_blocks(<String, String>{_kA: helper, _kB: copy}), isEmpty);
  });

  test('a copy whose lines are not all added gives no block', () {
    expect(
      _blocks(
        <String, String>{_kA: helper, _kB: helper},
        added: <String, Set<int>>{
          _kB: <int>{1, 2, 3, 4, 5},
        },
      ),
      isEmpty,
    );
  });

  test('two fully added copies give one block, the later path being the '
      'copy', () {
    expect(
      _spans(
        _blocks(
          <String, String>{_kB: helper, _kA: helper},
          added: <String, Set<int>>{_kB: _all(helper), _kA: _all(helper)},
        ),
      ),
      <(String, int, String, int, int)>[(_kB, 1, _kA, 1, 10)],
    );
  });

  test('a copy within the same file is found', () {
    final String twice = _source(<String>[
      ..._kHelper,
      'const int marker = 1;',
      ..._kHelper,
    ]);
    expect(
      _spans(
        _blocks(
          <String, String>{_kA: twice},
          added: <String, Set<int>>{_kA: _all(twice)},
        ),
      ),
      <(String, int, String, int, int)>[(_kA, 12, _kA, 1, 10)],
    );
  });

  test('a run of identical lines does not match itself less than minLines '
      'apart', () {
    final String run = _source(List<String>.filled(15, 'tick();'));
    expect(
      _blocks(
        <String, String>{_kA: run},
        added: <String, Set<int>>{_kA: _all(run)},
      ),
      isEmpty,
    );
  });

  test('shared import lines give no block', () {
    final String imports = _source(<String>[
      for (int i = 0; i < 10; i++) "import 'package:demo/src/f$i.dart';",
    ]);
    expect(_blocks(<String, String>{_kA: imports, _kB: imports}), isEmpty);
  });

  test('shared export and part lines give no block', () {
    final String directives = _source(<String>[
      for (int i = 0; i < 5; i++) "export 'src/e$i.dart';",
      for (int i = 0; i < 5; i++) "part 'p$i.dart';",
    ]);
    expect(
      _blocks(<String, String>{_kA: directives, _kB: directives}),
      isEmpty,
    );
  });

  test('id starts with C-, is stable across runs and differs by file', () {
    String id(String copy) => _blocks(
      <String, String>{_kA: helper, copy: helper},
      added: <String, Set<int>>{copy: _all(helper)},
    ).single.id;
    expect(id(_kB), startsWith('C-'));
    // lint-allow: smriti/vacuous-asserts — pins that the id is the same across two runs
    expect(id(_kB), id(_kB));
    expect(id(_kB), isNot(id(_kC)));
  });

  test('a copy that changes after 8 shared lines is an 8-line block', () {
    final String copy = _source(<String>[
      ..._kHelper.sublist(0, 8),
      '  return total;',
      '}',
    ]);
    expect(
      _spans(_blocks(<String, String>{_kA: helper, _kB: copy})),
      <(String, int, String, int, int)>[(_kB, 1, _kA, 1, 8)],
    );
  });

  test('a copy longer than its original is cut where the original ends', () {
    final String short = _source(_kHelper.sublist(0, 8));
    expect(
      _spans(_blocks(<String, String>{_kA: short, _kB: helper})),
      <(String, int, String, int, int)>[(_kB, 1, _kA, 1, 8)],
    );
  });

  test('the extension stops at the first line that is not in the diff', () {
    expect(
      _spans(
        _blocks(
          <String, String>{_kA: helper, _kB: helper},
          added: <String, Set<int>>{
            _kB: <int>{1, 2, 3, 4, 5, 6, 7, 8},
          },
        ),
      ),
      <(String, int, String, int, int)>[(_kB, 1, _kA, 1, 8)],
    );
  });

  test('an unchanged file that sorts after the added copy is the original', () {
    expect(
      _spans(
        _blocks(
          <String, String>{_kA: helper, _kB: helper},
          added: <String, Set<int>>{_kA: _all(helper)},
        ),
      ),
      <(String, int, String, int, int)>[(_kA, 1, _kB, 1, 10)],
    );
  });

  test('an unchanged later copy in the same file is the original of an added '
      'first copy', () {
    final String twice = _source(<String>[..._kHelper, ..._kHelper]);
    expect(
      _spans(
        _blocks(
          <String, String>{_kA: twice},
          added: <String, Set<int>>{_kA: _all(helper)},
        ),
      ),
      <(String, int, String, int, int)>[(_kA, 1, _kA, 11, 10)],
    );
  });

  test(
    'a repeated 8-line run in one file stops where it would overlap itself',
    () {
      final String run = _source(<String>[
        for (int n = 0; n < 3; n++) ..._kHelper.sublist(0, 8),
      ]);
      expect(
        _spans(
          _blocks(
            <String, String>{_kA: run},
            added: <String, Set<int>>{_kA: _all(run)},
          ),
        ),
        <(String, int, String, int, int)>[(_kA, 9, _kA, 1, 8)],
      );
    },
  );

  test('addedLineNumbers collects the added lines of each hunk and ignores '
      'deleted files', () {
    const String diff =
        '''
diff --git a/$_kA b/$_kA
index 1111111..2222222 100644
--- a/$_kA
+++ b/$_kA
@@ -0,0 +1,3 @@
+one
+two
+three
@@ -5 +9 @@
-old
+new
@@ -4,2 +3,0 @@
-gone
-gone too
diff --git a/$_kB b/$_kB
deleted file mode 100644
index 3333333..0000000
--- a/$_kB
+++ /dev/null
@@ -1,2 +0,0 @@
-gone
-gone too
''';
    expect(addedLineNumbers(diff), <String, Set<int>>{
      _kA: <int>{1, 2, 3, 9},
    });
  });
}
