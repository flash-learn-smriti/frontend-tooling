import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/snap_gate.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/recording_shell.dart';

void main() {
  late Fixture f;
  late RecordingShell shell;
  late StepContext ctx;
  late Workspace ws;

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
    ws = Workspace(f.dir.path, shell, files: const IoFileStore());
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

  test(
    'a clean snap reports the stable summary with empty data lists',
    () async {
      final GateResult r = await snap(ctx);

      expect(r.ok, isTrue);
      expect(r.summary, 'snap: 0 golden image(s) rendered, stable');
      expect(r.data, <String, Object?>{
        'changed': <String>[],
        'unstable': <String>[],
        'undeclared': <String>[],
        'missing_images': <String>[],
      });
    },
  );

  test('a step with no goldens passes without running flutter', () async {
    f.write(
      'docs/specs/topic/chains/01-first/01-04-d.md',
      stepFile(id: '01-04'),
    );
    final StepContext bare = await StepContext.load(
      ws,
      'topic',
      '01-04',
      git: gitFor(ws),
    );

    final GateResult r = await snap(bare);

    expect(r.ok, isTrue);
    expect(r.summary, 'no goldens declared');
    expect(
      shell.calls.where(((String, List<dynamic>) c) => c.$1 == 'flutter'),
      isEmpty,
    );
  });

  test('a golden outside the step packages is a GateError naming it', () async {
    f.write(
      'docs/specs/topic/chains/01-first/01-05-e.md',
      stepFile(
        id: '01-05',
        extra: 'goldens: [docs/specs/x_golden_test.dart]\n',
      ),
    );
    final StepContext outside = await StepContext.load(
      ws,
      'topic',
      '01-05',
      git: gitFor(ws),
    );

    expect(
      snap(outside),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          'docs/specs/x_golden_test.dart is outside [demo]',
        ),
      ),
    );
  });

  test('a golden that differs from its own render on the second pass is '
      'unstable', () async {
    shell
      ..on(isRender, const ProcResult(0, '', ''))
      ..on(
        (String exe, List<String> args) =>
            exe == 'flutter' && !args.contains('--update-goldens'),
        const ProcResult(1, _goldenFailure, ''),
      );

    final GateResult r = await snap(ctx);

    expect(r.ok, isFalse);
    expect(r.summary, '1 golden(s) differ from their own render');
    expect(r.data['unstable'], <String>['packages/demo: a golden renders']);
  });

  test('a render that fails twice keeps its failing case in details', () async {
    shell.on(isRender, const ProcResult(1, _goldenFailure, ''));

    final GateResult r = await snap(ctx);

    expect(r.summary, 'packages/demo: goldens failed to render');
    expect(r.details['packages/demo.render'], <Map<String, Object?>>[
      <String, Object?>{
        'name': 'a golden renders',
        'file': 'test/goldens/a_golden_test.dart',
        'result': 'failure',
      },
    ]);
  });

  test('a golden image the test names but no run wrote is missing', () async {
    f.write(
      'packages/demo/test/goldens/a_golden_test.dart',
      "// golden\nfileName: 'answer'\n",
    );

    final GateResult r = await snap(ctx);

    expect(r.ok, isFalse);
    expect(r.summary, '1 golden image(s) were not written');
    expect(r.data['missing_images'], <String>[
      'packages/demo/test/goldens/ci/answer.png',
    ]);
  });
}

const String _goldenFailure =
    '{"type":"suite","suite":{"id":0,"path":"test/goldens/a_golden_test.dart"}}\n'
    '{"type":"testStart","test":{"id":1,"name":"a golden renders","suiteID":0}}\n'
    '{"type":"testDone","testID":1,"result":"failure"}';
