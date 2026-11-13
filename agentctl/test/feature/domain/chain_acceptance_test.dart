import 'package:agentctl/src/feature/domain/chain_issue.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';
import '../../support/recording_shell.dart';

void main() {
  Workspace workspace() =>
      Workspace('/w', RecordingShell(), files: MemoryFileStore());

  test("holds the bodies of the behaviour notes the chain's steps cite at format 4 (A18)", () {
    final ws = workspace();
    final cites = planStep(1, 1, 'tool/agentctl', cases: ['pins it (A3)']);
    final silent = planStep(1, 2, 'tool/agentctl', cases: ['pins nothing']);
    final plan = planOf([
      [cites, silent],
    ], format: 4);
    writeStep(ws, cites);
    writeStep(ws, silent);
    ws.write(plan.requirements, '# requirements\n');
    ws.write(
      'docs/specs/topic/notes/a3_x.md',
      '---\nkind: behaviour\nid: A3\ntopic: topic\n---\nGiven x, then y.\n',
    );
    ws.write(
      'docs/specs/topic/notes/a4_y.md',
      '---\nkind: behaviour\nid: A4\ntopic: topic\n---\nUncited body.\n',
    );

    final text = chainAcceptance(ws, plan, plan.chains.single);

    expect(text, contains('Given x, then y.'));
    expect(text, isNot(contains('Uncited body.')));
  });

  test('holds the requirements.md bullets at format 3 (A18)', () {
    final ws = workspace();
    final cites = planStep(1, 1, 'tool/agentctl', cases: ['pins it (A3)']);
    final plan = planOf([
      [cites],
    ]);
    writeStep(ws, cites);
    ws.write(
      plan.requirements,
      '# r\n\n- **A3** — cited bullet.\n- **A4** — other bullet.\n',
    );

    final text = chainAcceptance(ws, plan, plan.chains.single);

    expect(text, contains('cited bullet.'));
    expect(text, isNot(contains('other bullet.')));
  });

  test(
    'holds nothing at format 4 when no step of the chain cites an id (A18)',
    () {
      final ws = workspace();
      final silent = planStep(1, 1, 'tool/agentctl', cases: ['pins nothing']);
      final plan = planOf([
        [silent],
      ], format: 4);
      writeStep(ws, silent);
      ws.write(plan.requirements, '# requirements\n');
      ws.write(
        'docs/specs/topic/notes/a3_x.md',
        '---\nkind: behaviour\nid: A3\ntopic: topic\n---\nGiven x, then y.\n',
      );

      expect(chainAcceptance(ws, plan, plan.chains.single).trim(), isEmpty);
    },
  );
}
