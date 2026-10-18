import 'dart:io';

import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/chain_run_harness.dart';
import '../../../support/fake_github.dart';
import '../../../support/fake_runner.dart';

void main() {
  late Fixture f;
  late Directory origin;
  late StatePaths paths;

  setUp(() async {
    (f, origin) = await chainFixture();
    paths = StatePaths(
      Directory.systemTemp.createTempSync('agentctl_state_').path,
    );
  });
  tearDown(() {
    f.dispose();
    origin.deleteSync(recursive: true);
    Directory(paths.dir).deleteSync(recursive: true);
  });

  group('the posted review checks itself', () {
    FakeRunner oneFinding() {
      var reviewed = false;
      return FakeRunner((spec) {
        if (spec.role == 'spec-reviewer' && !reviewed) {
          reviewed = true;
          return result(spec, {
            'findings': [
              {
                'title': 'off by one',
                'file': 'packages/demo/lib/demo.dart',
                'line': 1,
                'category': 'correctness',
                'package': 'packages/demo',
                'body': 'b',
                'spec_ref': 'A1',
              },
            ],
          });
        }
        if (spec.role == 'skeptic') {
          return verdicts(spec);
        }
        return defaultAgent(f, spec);
      });
    }

    Future<int> run(FakeGitHub gh) => chainRun(
      f,
      paths,
      runner: oneFinding(),
      gates: FakeGates(),
      gh: gh,
    ).run();

    List<String> reviews(FakeGitHub gh) => [
      for (final e in gh.events)
        if (e.startsWith('review ')) e,
    ];

    test('a finding that shows inline is posted once', () async {
      final gh = FakeGitHub();
      expect(await run(gh), 0);
      expect(reviews(gh), ['review 1', 'review 0']);
    });

    test('a finding GitHub lost is posted again', () async {
      final gh = FakeGitHub()..dropInlineComments = 1;
      expect(await run(gh), 0);
      expect(reviews(gh), ['review 1', 'review 1', 'review 0']);
      expect(gh.inlineComments.where((c) => c.contains('S1 · ')), hasLength(1));
    });

    test('a finding lost twice goes into a review body', () async {
      final gh = FakeGitHub()..dropInlineComments = 2;
      expect(await run(gh), 0);
      expect(reviews(gh), ['review 1', 'review 1', 'review 0', 'review 0']);
      expect(
        gh.posted.where((t) => t.contains('off by one')).join('\n'),
        contains('packages/demo/lib/demo.dart:1'),
      );
    });

    test('a review that cannot be read back is not posted again', () async {
      final gh = FakeGitHub()..failures['reviewComments'] = 1000;
      expect(await run(gh), 0);
      expect(reviews(gh), ['review 1', 'review 0']);
    });

    test('a review with no findings is not read back', () async {
      final gh = FakeGitHub()..failures['reviewComments'] = 1000;
      await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: FakeGates(),
        gh: gh,
      ).run();
      expect(gh.displayed.where((m) => m == 'reviewComments'), isEmpty);
    });
  });
}
