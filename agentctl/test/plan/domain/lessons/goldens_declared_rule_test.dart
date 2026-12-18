import 'package:agentctl/src/plan/domain/lessons/goldens_declared_rule.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../../support/recording_shell.dart';

const String _kKey = 'declare goldens:, or goldens: none — <reason>';

void main() {
  List<String> issues(String file, {String? goldens}) {
    final Workspace ws = Workspace(
      '/w',
      RecordingShell(),
      files: MemoryFileStore(),
    )..write('packages/p/pubspec.yaml', 'name: p\n');
    final String source =
        '---\nid: 01-01\npackages: [p]\n'
        'files:\n  - $file\n'
        '${goldens == null ? '' : '$goldens\n'}'
        "---\n# 01-01\n\n## Do\n\n- x\n\n## Don't\n\n- y\n";
    final Step step = Step.parse(
      'docs/specs/topic/chains/01-a/01-01-a.md',
      source,
    );
    return goldensDeclaredIssues(ws, step);
  }

  const String widget = 'packages/p/lib/src/presentation/widgets/tile.dart';

  group('goldens declared', () {
    test('a widget file without goldens is an issue', () {
      expect(issues(widget), <Matcher>[contains(_kKey)]);
    });

    test('a _page.dart under presentation without goldens is an issue', () {
      expect(
        issues('packages/p/lib/src/presentation/home_page.dart'),
        <Matcher>[contains(_kKey)],
      );
    });

    test('any file under packages/design/lib is UI', () {
      expect(issues('packages/design/lib/src/colors.dart'), <Matcher>[
        contains(_kKey),
      ]);
    });

    test('a non-empty goldens list satisfies the rule', () {
      expect(
        issues(widget, goldens: 'goldens:\n  - test/goldens/tile.png'),
        isEmpty,
      );
    });

    test('goldens: none with a reason satisfies the rule', () {
      expect(
        issues(widget, goldens: 'goldens: "none — no visual change"'),
        isEmpty,
      );
      expect(
        issues(widget, goldens: 'goldens: "none - no visual change"'),
        isEmpty,
      );
    });

    test('goldens: none without a reason is an issue', () {
      expect(issues(widget, goldens: 'goldens: none'), <Matcher>[
        contains(_kKey),
      ]);
      expect(issues(widget, goldens: 'goldens: "none — "'), <Matcher>[
        contains(_kKey),
      ]);
    });

    test('a bloc file under presentation is not UI', () {
      expect(
        issues('packages/p/lib/src/presentation/bloc/x_bloc.dart'),
        isEmpty,
      );
    });

    test('a domain file is not UI', () {
      expect(issues('packages/p/lib/src/domain/x.dart'), isEmpty);
    });
  });
}
