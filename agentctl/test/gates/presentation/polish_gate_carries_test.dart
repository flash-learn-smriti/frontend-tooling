import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/polish_gate.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/recording_shell.dart';

const String _kCarry =
    'carries:\n'
    '  - {rule: prefer_final_locals, file: packages/demo/lib/demo.dart, '
    'cleared_by: 01-02}\n';

void main() {
  late Fixture f;
  late RecordingShell shell;

  setUp(() async {
    f = await Fixture.create();
    shell = RecordingShell(passThrough: (String exe, _) => exe == 'git');
  });
  tearDown(() => f.dispose());

  void analyzerReports() => shell.on(
    (String e, List<String> a) => e == 'dart' && a.first == 'analyze',
    ProcResult(
      0,
      'INFO|LINT|PREFER_FINAL_LOCALS|${f.dir.path}/packages/demo/lib/'
          'demo.dart|4|12|3|Local variables should be final.',
      '',
    ),
  );

  Future<StepContext> load(String id) {
    final Workspace ws = Workspace(
      f.dir.path,
      shell,
      files: const IoFileStore(),
    );
    return StepContext.load(ws, 'topic', id, git: gitFor(ws));
  }

  void carryOn01() => f.write(
    'docs/specs/topic/chains/01-first/01-01-a.md',
    stepFile(id: '01-01', extra: _kCarry),
  );

  group('polish with carries:', () {
    test('accepts an analyzer diagnostic the step carries', () async {
      carryOn01();
      analyzerReports();

      final GateResult r = await polish(await load('01-01'), thenVerify: true);

      expect(r.gate, 'polish-verify');
      expect(r.ok, isTrue, reason: r.summary);
    });

    test('still fails a diagnostic the step does not list', () async {
      carryOn01();
      shell.on(
        (String e, List<String> a) => e == 'dart' && a.first == 'analyze',
        ProcResult(
          0,
          'INFO|LINT|PREFER_FINAL_LOCALS|${f.dir.path}/packages/demo/lib/'
              'demo.dart|4|12|3|Local variables should be final.\n'
              'INFO|LINT|UNNECESSARY_NEW|${f.dir.path}/packages/demo/lib/'
              'demo.dart|9|1|3|Unnecessary new.',
          '',
        ),
      );

      final GateResult r = await polish(await load('01-01'), thenVerify: true);

      expect(r.ok, isFalse);
      expect(r.summary, contains('1 analyzer diagnostic'));
      expect(r.summary, contains('unnecessary_new'));
      expect(r.summary, isNot(contains('prefer_final_locals')));
    });

    test('does not accept the rule in another file', () async {
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile(
          id: '01-01',
          extra: _kCarry.replaceFirst('demo.dart', 'other.dart'),
        ),
      );
      analyzerReports();

      final GateResult r = await polish(await load('01-01'), thenVerify: true);

      expect(r.ok, isFalse);
      expect(r.summary, contains('prefer_final_locals'));
    });

    test('accepts a custom lint violation the step carries', () async {
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile(
          id: '01-01',
          extra: _kCarry.replaceFirst('prefer_final_locals', 'smriti/clock'),
        ),
      );
      shell.on(
        (String e, List<String> a) =>
            e == 'dart' &&
            a.take(3).join(' ') == 'run tool/ws_runner/bin/ws.dart lint',
        const ProcResult(
          1,
          '1 custom lint violation(s); fix each as its guide says:\n'
              '- packages/demo/lib/demo.dart:1 smriti/clock: raw clock (g)\n',
          '',
        ),
      );

      final GateResult r = await polish(await load('01-01'), thenVerify: true);

      expect(r.ok, isTrue, reason: r.summary);
    });

    test('the step named in cleared_by fails while the diagnostic is '
        'still present', () async {
      carryOn01();
      analyzerReports();

      final GateResult r = await polish(await load('01-02'), thenVerify: true);

      expect(r.gate, 'polish');
      expect(r.ok, isFalse);
      expect(r.summary, contains('prefer_final_locals'));
    });

    test('the step named in cleared_by passes once the diagnostic is '
        'gone', () async {
      carryOn01();

      final GateResult r = await polish(await load('01-02'), thenVerify: true);

      expect(r.ok, isTrue, reason: r.summary);
    });

    test('the verdict lists what it accepted under carried', () async {
      carryOn01();
      analyzerReports();

      final GateResult r = await polish(await load('01-01'), thenVerify: true);

      expect(r.data['carried'], isNotNull);
      expect(
        (r.data['carried']! as List<Object?>).join('\n'),
        allOf(contains('prefer_final_locals'), contains('01-02')),
      );
    });
  });
}
