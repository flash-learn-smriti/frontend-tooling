import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  const String path = 'packages/a/lib/src/presentation/pages/a_page.dart';
  List<int> run(String src) =>
      violationLines(PageStructureRule(), src, path: path);

  test('passes one public page that builds a provider, in its state too', () {
    expect(
      run(
        'class APage extends StatelessWidget {\n'
        '  Widget build(BuildContext c) => BlocProvider<X>(create: f, child: _V());\n'
        '}\n'
        'class _V extends StatelessWidget {}\n',
      ),
      isEmpty,
    );
    expect(
      run(
        'class APage extends StatefulWidget {}\n'
        'class _APageState extends State<APage> {\n'
        '  Widget build(BuildContext c) => FeatureScope(child: x);\n'
        '}\n',
      ),
      isEmpty,
    );
  });

  test('flags a page with no scope or provider', () {
    expect(
      run(
        'class APage extends StatelessWidget {\n  Widget build(c) => Text(x);\n}\n',
      ),
      <int>[1],
    );
  });

  test('flags a page file with another public widget and with no page', () {
    expect(
      run(
        'class APage extends StatelessWidget { Widget build(c) => BlocProvider(); }\n'
        'class AView extends StatelessWidget {}\n',
      ),
      <int>[2],
    );
    expect(run('class _A {}\n'), <int>[1]);
  });

  test('skips part files', () {
    expect(run("part of 'a_page.dart';\nclass AView {}\n"), isEmpty);
  });
}
