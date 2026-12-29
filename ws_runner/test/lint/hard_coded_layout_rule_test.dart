import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import '../support/fixture_host.dart';
import 'support/run_rule.dart';

const String _uiPath = 'packages/feature_x/lib/src/presentation/widgets/a.dart';
const String _tail =
    '; use a `UiConfig` constant or a purpose-named top-level const '
    '(placement: design_system#Non-negotiables)';

List<String> _messages(String source, {String path = _uiPath}) =>
    violationMessages(const HardCodedLayoutRule(), source, path: path);

void main() {
  setUpAll(kFixtureHost.applyLayout);

  test('reports each positional literal of one call in source order', () {
    expect(_messages('final a = EdgeInsets.fromLTRB(1, 0, 3, 4);\n'), <String>[
      '1 literal 1 in `EdgeInsets.fromLTRB(`$_tail',
      '1 literal 3 in `EdgeInsets.fromLTRB(`$_tail',
      '1 literal 4 in `EdgeInsets.fromLTRB(`$_tail',
    ]);
  });

  test('names the call and argument of each flagged literal', () {
    expect(
      _messages(
        'final a = SizedBox(height: 8);\n'
        'final b = Progress(strokeWidth: 2.5);\n'
        'final c = Material(elevation: 4);\n'
        'final d = Duration(seconds: 3);\n'
        'final e = Duration(microseconds: 9);\n'
        'final f = BorderRadius.circular(4);\n',
      ),
      <String>[
        '1 literal 8 in `SizedBox(height:)`$_tail',
        '2 literal 2.5 in `strokeWidth:`$_tail',
        '3 literal 4 in `elevation:`$_tail',
        '4 literal 3 in `Duration(seconds:)`$_tail',
        '5 literal 9 in `Duration(microseconds:)`$_tail',
        '6 literal 4 in `BorderRadius.circular(`$_tail',
      ],
    );
  });

  test('orders motion units and box sides by a fixed list, not by source', () {
    expect(
      _messages(
        'final a = Duration(milliseconds: 1, seconds: 2);\n'
        'final b = SizedBox(height: 8, width: 16);\n',
      ),
      <String>[
        '1 literal 2 in `Duration(seconds:)`$_tail',
        '1 literal 1 in `Duration(milliseconds:)`$_tail',
        '2 literal 16 in `SizedBox(width:)`$_tail',
        '2 literal 8 in `SizedBox(height:)`$_tail',
      ],
    );
  });

  test('allows zero, non-literal values and calls outside the list', () {
    expect(
      violationLines(
        const HardCodedLayoutRule(),
        'final a = Duration(seconds: 0);\n'
        'final b = SizedBox(height: 0);\n'
        'final c = Progress(strokeWidth: 0.0);\n'
        'final d = Duration(seconds: n);\n'
        'final e = EdgeInsets.all(size);\n'
        'final f = SizedBox(width: box.w);\n'
        'final g = Radius.elliptical(4, 2);\n'
        'final h = EdgeInsets(8);\n',
        path: _uiPath,
      ),
      isEmpty,
    );
  });

  test('flags a negative literal', () {
    expect(
      violationLines(
        const HardCodedLayoutRule(),
        'final a = SizedBox(width: -4);\n',
        path: _uiPath,
      ),
      <int>[1],
    );
  });

  test('reads an import-prefixed constructor as its bare name', () {
    expect(_messages('final a = ui.SizedBox(width: 16);\n'), <String>[
      '1 literal 16 in `SizedBox(width:)`$_tail',
    ]);
  });

  test('reads an import-prefixed static call with its owner', () {
    expect(_messages('final a = ui.EdgeInsets.all(8);\n'), <String>[
      '1 literal 8 in `EdgeInsets.all(`$_tail',
    ]);
  });

  test('keeps the minus sign of a negative literal in its message', () {
    expect(_messages('final a = SizedBox(width: -4);\n'), <String>[
      '1 literal -4 in `SizedBox(width:)`$_tail',
    ]);
  });

  test('does not read a method on a lowercase receiver as a constructor', () {
    expect(
      violationLines(
        const HardCodedLayoutRule(),
        'final a = box.resize(width: 16);\n',
        path: _uiPath,
      ),
      isEmpty,
    );
  });

  test('exempts a top-level const initializer but not a top-level final', () {
    expect(
      violationLines(
        const HardCodedLayoutRule(),
        'const kR = BorderRadius.circular(4);\n'
        'final kS = BorderRadius.circular(4);\n',
        path: _uiPath,
      ),
      <int>[2],
    );
  });

  test('still flags a const Duration declared inside a function body', () {
    expect(
      violationLines(
        const HardCodedLayoutRule(),
        'void f() {\n'
        '  const d = Duration(seconds: 1);\n'
        '}\n',
        path: _uiPath,
      ),
      <int>[2],
    );
  });

  test('ignores files outside UI code', () {
    expect(
      violationLines(
        const HardCodedLayoutRule(),
        'final a = EdgeInsets.all(8);\n',
        path: 'packages/design/lib/src/theme/app_theme.dart',
      ),
      isEmpty,
    );
  });
}
