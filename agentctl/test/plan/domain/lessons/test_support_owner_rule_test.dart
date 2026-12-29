import 'package:agentctl/src/plan/domain/lessons/test_support_owner_rule.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../../support/plan_builders.dart';
import '../../../support/recording_shell.dart';

const String _kFake = 'packages/p/test/support/fake.dart';
const String _kOther = 'packages/p/test/support/other.dart';

String _missing(Step step, String file) =>
    '${step.path}: files: $file does not exist and no earlier step in the chain creates it';

Step _step(
  int chain,
  int n, {
  List<String> files = const <String>[],
  List<String> tests = const <String>[],
}) {
  final String id = '${two(chain)}-${two(n)}';
  final String filesYaml = files.isEmpty
      ? ''
      : 'files:\n${files.map((String f) => '  - $f\n').join()}';
  final String testsYaml = tests.isEmpty
      ? ''
      : 'tests:\n${tests.map((String f) => '  - file: $f\n    cases:\n      - "case"\n').join()}';
  return Step.parse(
    'docs/specs/topic/chains/${two(chain)}-a/$id-a.md',
    '---\nid: $id\npackages: [p]\n$filesYaml$testsYaml'
        '---\n# $id\n\n## Do\n\n- x\n',
  );
}

void main() {
  Workspace newWs() =>
      Workspace('/w', RecordingShell(), files: MemoryFileStore())
        ..write('packages/p/pubspec.yaml', 'name: p\n');

  List<String> issues(
    Workspace ws,
    List<List<Step>> chains,
    int chain,
    int index,
  ) {
    final Plan plan = planOf(chains, format: 4);
    return testSupportOwnerIssues(ws, plan, chains[chain][index]);
  }

  group('test support owner', () {
    test('a support file that exists in the workspace has no issue', () {
      final Workspace ws = newWs()..write(_kFake, '');
      final Step step = _step(1, 1, files: <String>[_kFake]);
      expect(
        issues(
          ws,
          <List<Step>>[
            <Step>[step],
          ],
          0,
          0,
        ),
        isEmpty,
      );
    });

    test('a missing support file with no earlier step is an issue', () {
      final Step step = _step(1, 1, files: <String>[_kFake]);
      expect(
        issues(
          newWs(),
          <List<Step>>[
            <Step>[step],
          ],
          0,
          0,
        ),
        orderedEquals(<dynamic>[
          allOf(
            startsWith('${step.path}: '),
            contains('files: $_kFake does not exist'),
            contains('no earlier step in the chain creates it'),
          ),
        ]),
      );
    });

    test('an earlier step of the chain listing it in files has no issue', () {
      final Step first = _step(1, 1, files: <String>[_kFake]);
      final Step second = _step(1, 2, files: <String>[_kFake]);
      expect(
        issues(
          newWs(),
          <List<Step>>[
            <Step>[first, second],
          ],
          0,
          1,
        ),
        isEmpty,
      );
    });

    test('an earlier step of the chain listing it in tests has no issue', () {
      final Step first = _step(1, 1, tests: <String>[_kFake]);
      final Step second = _step(1, 2, files: <String>[_kFake]);
      expect(
        issues(
          newWs(),
          <List<Step>>[
            <Step>[first, second],
          ],
          0,
          1,
        ),
        isEmpty,
      );
    });

    test('a later step of the chain does not count as an owner', () {
      final Step first = _step(1, 1, files: <String>[_kFake]);
      final Step second = _step(1, 2, files: <String>[_kFake]);
      expect(
        issues(
          newWs(),
          <List<Step>>[
            <Step>[first, second],
          ],
          0,
          0,
        ),
        contains(contains('no earlier step in the chain creates it')),
      );
    });

    test('a step in another chain does not count as an owner', () {
      final Step other = _step(1, 1, files: <String>[_kFake]);
      final Step step = _step(2, 1, files: <String>[_kFake]);
      expect(
        issues(
          newWs(),
          <List<Step>>[
            <Step>[other],
            <Step>[step],
          ],
          1,
          0,
        ),
        contains(contains('no earlier step in the chain creates it')),
      );
    });

    test('files outside test/support are ignored', () {
      final Step step = _step(1, 1, files: <String>['packages/p/lib/a.dart']);
      expect(
        issues(
          newWs(),
          <List<Step>>[
            <Step>[step],
          ],
          0,
          0,
        ),
        isEmpty,
      );
    });

    test('a step with no support files has no issue', () {
      final Step step = _step(1, 1);
      expect(
        issues(
          newWs(),
          <List<Step>>[
            <Step>[step],
          ],
          0,
          0,
        ),
        isEmpty,
      );
    });

    test('only the missing support file is reported when a sibling exists', () {
      final Workspace ws = newWs()..write(_kOther, '');
      final Step step = _step(1, 1, files: <String>[_kFake, _kOther]);
      expect(
        issues(
          ws,
          <List<Step>>[
            <Step>[step],
          ],
          0,
          0,
        ),
        orderedEquals(<dynamic>[_missing(step, _kFake)]),
      );
    });

    test(
      'reports each missing support file in the order the step lists them',
      () {
        final Step step = _step(1, 1, files: <String>[_kOther, _kFake]);
        expect(
          issues(
            newWs(),
            <List<Step>>[
              <Step>[step],
            ],
            0,
            0,
          ),
          orderedEquals(<dynamic>[
            _missing(step, _kOther),
            _missing(step, _kFake),
          ]),
        );
      },
    );

    test('an owner two steps back in the chain has no issue', () {
      final Step first = _step(1, 1, files: <String>[_kFake]);
      final Step middle = _step(1, 2, files: <String>['packages/p/lib/a.dart']);
      final Step last = _step(1, 3, files: <String>[_kFake]);
      expect(
        issues(
          newWs(),
          <List<Step>>[
            <Step>[first, middle, last],
          ],
          0,
          2,
        ),
        isEmpty,
      );
    });

    test('a path that only resembles test/support is ignored', () {
      final Step step = _step(
        1,
        1,
        files: <String>['packages/p/test/supporting/x.dart'],
      );
      expect(
        issues(
          newWs(),
          <List<Step>>[
            <Step>[step],
          ],
          0,
          0,
        ),
        isEmpty,
      );
    });
  });
}
