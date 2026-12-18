import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

void main() {
  test('flags a .gitkeep beside another file, not one alone', () {
    final List<LintViolation> v = LintEngine(<LintRule>[StrayGitkeepRule()])
        .run(<String, String>{
          'packages/a/lib/src/x/.gitkeep': '',
          'packages/a/lib/src/x/x.dart': '',
          'packages/a/lib/src/y/.gitkeep': '',
        });
    expect(v.map((LintViolation x) => '${x.path}:${x.line}'), <String>[
      'packages/a/lib/src/x/.gitkeep:1',
    ]);
  });

  group('pinned behaviour', () {
    test('flags only .gitkeep files, by basename', () {
      final List<LintViolation> v = LintEngine(<LintRule>[StrayGitkeepRule()])
          .run(<String, String>{
            'packages/a/x/.gitkeep': '',
            'packages/a/x/gitkeep': '',
            'packages/a/y/a.gitkeep': '',
            'packages/a/y/z.dart': '',
          });
      expect(v.map((LintViolation x) => x.path), <String>[
        'packages/a/x/.gitkeep',
      ]);
    });

    test('a workspace sibling makes a lone target .gitkeep stray', () {
      final List<LintViolation> v = LintEngine(<LintRule>[StrayGitkeepRule()])
          .run(<String, String>{
            'packages/a/x/.gitkeep': '',
          }, workspace: () => <String, String>{'packages/a/x/x.dart': ''});
      expect(v.single.path, 'packages/a/x/.gitkeep');
    });
  });

  group('gating hooks (need LintRule.reportsOn)', () {
    test('reportsOn is true only for a .gitkeep basename', () {
      final StrayGitkeepRule r = StrayGitkeepRule();
      expect(r.reportsOn('packages/a/x/.gitkeep'), isTrue);
      expect(r.reportsOn('.gitkeep'), isTrue);
      expect(r.reportsOn('analysis_options.yaml'), isFalse);
      expect(r.reportsOn('packages/a/lib/a.dart'), isFalse);
    });

    test('a non-.gitkeep target does not read the workspace', () {
      int calls = 0;
      LintEngine(<LintRule>[StrayGitkeepRule()]).run(
        <String, String>{'analysis_options.yaml': ''},
        workspace: () {
          calls++;
          return <String, String>{};
        },
      );
      expect(calls, 0);
    });
  });
}
