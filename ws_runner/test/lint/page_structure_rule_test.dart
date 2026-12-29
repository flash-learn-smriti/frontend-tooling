import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  const String path = 'packages/a/lib/src/presentation/pages/a_page.dart';
  List<int> run(String src) =>
      violationLines(const PageStructureRule(), src, path: path);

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

  test('flags a second page and names it, with the exact message', () {
    expect(
      violationMessages(
        const PageStructureRule(),
        'class APage extends StatelessWidget { Widget build(c) => BlocProvider(); }\n'
        'class BPage extends StatelessWidget {}\n',
        path: path,
      ),
      <String>['2 one `…Page` per file; move BPage out'],
    );
  });

  test('reports all three kinds, sorted by line', () {
    const String publicMsg =
        'AView is public in a page file; make it private or move it to '
        'presentation/widgets/';
    const String noProviderMsg =
        'APage builds no scope or provider; a page builds `FeatureScope`/'
        '`BlocProvider` and hands a view the rest';
    expect(
      violationMessages(
        const PageStructureRule(),
        'class AView {}\n'
        'class APage extends StatelessWidget { Widget build(c) => Text(x); }\n'
        'class BPage extends StatelessWidget {}\n',
        path: path,
      ),
      <String>[
        '1 $publicMsg',
        '2 $noProviderMsg',
        '3 one `…Page` per file; move BPage out',
      ],
    );
  });

  test('a provider outside the page and its state does not count', () {
    expect(
      run(
        'class APage extends StatelessWidget { Widget build(c) => Text(x); }\n'
        'class _V extends StatelessWidget { Widget build(c) => BlocProvider(); }\n',
      ),
      <int>[1],
    );
  });

  test('a scope named as a method target or a method name counts', () {
    expect(
      run(
        'class APage extends StatelessWidget { Widget build(c) => FeatureScope.of(c); }\n',
      ),
      isEmpty,
    );
    expect(
      run(
        'class APage extends StatelessWidget { Widget build(c) => makeScope(); }\n',
      ),
      isEmpty,
    );
  });

  test('a scope or provider type reached through a qualifier counts', () {
    expect(
      run(
        'class APage extends StatelessWidget { Widget build(c) => Deps.FeatureScope.of(c); }\n',
      ),
      isEmpty,
    );
    expect(
      run(
        'class APage extends StatelessWidget { Widget build(c) => app.FeatureScope(child: x); }\n',
      ),
      isEmpty,
    );
  });

  test(
    'a property of a scope-like name does not count, its type is unknown',
    () {
      expect(
        run(
          'class APage extends StatelessWidget { Widget build(c) => Deps.featureScope.wrap(x); }\n',
        ),
        <int>[1],
      );
      expect(
        run(
          'class APage extends StatelessWidget { Widget build(c) => x.buildScope(); }\n',
        ),
        <int>[1],
      );
    },
  );

  test('a private page-named class is not the page', () {
    expect(
      run(
        'class _APage extends StatelessWidget {}\n'
        'class APage extends StatelessWidget { Widget build(c) => BlocProvider(); }\n',
      ),
      isEmpty,
    );
  });
}
