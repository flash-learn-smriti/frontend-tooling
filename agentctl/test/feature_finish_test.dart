import 'dart:io';

import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/feature/presentation/feature_finish.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '_fixture.dart';
import 'support/fake_github.dart';

void main() {
  late Fixture f;
  late StatePaths state;
  late FakeGitHub gh;
  final List<String> said = <String>[];

  setUp(() async {
    f = await Fixture.create();
    state = StatePaths(
      Directory.systemTemp.createTempSync('agentctl_state_').path,
      files: const IoFileStore(),
    );
    gh = FakeGitHub()
      ..prs['feat-topic'] = const PullRequest(
        9,
        'u',
        'MERGED',
        base: 'dev',
        head: 'feat-topic',
      );
    said.clear();
  });
  tearDown(() {
    f.dispose();
    if (Directory(state.dir).existsSync()) {
      Directory(state.dir).deleteSync(recursive: true);
    }
  });

  Future<void> finish() async {
    await featureFinish(
      f.ws,
      'topic',
      gh,
      said.add,
      yes: true,
      state: state,
      repoFor: repoFor,
    );
  }

  File stateFile(String rel) => File(p.join(state.dir, rel))
    ..createSync(recursive: true)
    ..writeAsStringSync('from the state dir: $rel\n');

  test('copies the note and ledger of a chain that never wrapped up before '
      'the state dir goes', () async {
    stateFile('runs/chain-01.md');
    stateFile('chain-01.jsonl');
    await finish();
    expect(
      f.ws.read('docs/specs/topic/runs/chain-01.md'),
      'from the state dir: runs/chain-01.md\n',
    );
    expect(
      f.ws.read('docs/specs/topic/runs/assets/chain-01.jsonl'),
      'from the state dir: chain-01.jsonl\n',
    );
    expect(Directory(state.dir).existsSync(), isFalse);
  });

  test('leaves the committed note of a finished chain alone', () async {
    stateFile('runs/chain-01.md');
    stateFile('chain-01.jsonl');
    f
      ..write('docs/specs/topic/runs/chain-01.md', 'committed\n')
      ..write('docs/specs/topic/runs/assets/chain-01.jsonl', 'committed\n');
    await finish();
    expect(f.ws.read('docs/specs/topic/runs/chain-01.md'), 'committed\n');
    expect(
      f.ws.read('docs/specs/topic/runs/assets/chain-01.jsonl'),
      'committed\n',
    );
  });

  test('a chain with only a ledger gets the ledger', () async {
    stateFile('chain-02.jsonl');
    await finish();
    expect(f.ws.exists('docs/specs/topic/runs/chain-02.md'), isFalse);
    expect(f.ws.exists('docs/specs/topic/runs/assets/chain-02.jsonl'), isTrue);
  });

  test('feature-finish removes the trusted worktree', () async {
    await f.git(<String>[
      'worktree',
      'add',
      '-q',
      '--detach',
      state.trustedDir,
      'HEAD',
    ]);
    File(p.join(state.trustedDir, 'untracked.txt')).writeAsStringSync('x');
    await finish();
    expect(Directory(state.trustedDir).existsSync(), isFalse);
    expect(Directory(state.dir).existsSync(), isFalse);
    expect(
      await f.git(<String>['worktree', 'list', '--porcelain']),
      isNot(contains('trusted')),
    );
  });
}
