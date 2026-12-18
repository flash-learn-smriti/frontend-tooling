import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/snap_gate.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/recording_shell.dart';

void main() {
  late Fixture f;
  late RecordingShell shell;
  late StepContext ctx;

  setUp(() async {
    (f = await Fixture.create())
      ..write(
        'docs/specs/topic/chains/01-first/01-03-c.md',
        stepFile(
          id: '01-03',
          extra: 'goldens: [packages/demo/test/goldens/a_golden_test.dart]\n',
        ),
      )
      ..write('packages/demo/test/goldens/a_golden_test.dart', '// golden\n');
    shell = RecordingShell(passThrough: (String exe, _) => exe == 'git');
    final Workspace ws = Workspace(
      f.dir.path,
      shell,
      files: const IoFileStore(),
    );
    ctx = await StepContext.load(ws, 'topic', '01-03', git: gitFor(ws));
  });
  tearDown(() => f.dispose());

  bool isRender(String exe, List<String> args) =>
      exe == 'flutter' && args.contains('--update-goldens');

  int renders() => <(String, List<dynamic>)>[
    for (final (String e, List<dynamic> a) in shell.calls)
      if (isRender(e, a.cast<String>())) (e, a),
  ].length;

  test('a render that fails once is run again, and the second pass '
      'carries no render problem (G5)', () async {
    shell.onEach(isRender, <ProcResult>[
      const ProcResult(1, '', 'flaky'),
      const ProcResult(0, '', ''),
    ]);

    final GateResult r = await snap(ctx);

    expect(renders(), 2);
    expect(r.summary, isNot(contains('failed to render')));
    expect(r.details, isNot(contains('packages/demo.render')));
  });

  test('a render that fails twice reports failed to render after exactly '
      'one retry (G5)', () async {
    shell.on(isRender, const ProcResult(1, '', 'still broken'));

    final GateResult r = await snap(ctx);

    expect(renders(), 2);
    expect(r.ok, isFalse);
    expect(r.summary, contains('packages/demo: goldens failed to render'));
  });

  test('a render that passes first time is not run again (G5)', () async {
    shell.on(isRender, const ProcResult(0, '', ''));

    await snap(ctx);

    expect(renders(), 1);
  });
}
