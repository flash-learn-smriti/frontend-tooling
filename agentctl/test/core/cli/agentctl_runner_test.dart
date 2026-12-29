import 'dart:convert';

import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/cli/agentctl_runner.dart';
import 'package:agentctl/src/core/provide.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

class _NoShell implements Shell {
  @override
  Future<ProcResult> run(String executable, List<String> args, {String? cwd}) =>
      throw UnimplementedError();

  @override
  Future<ProcResult> runWithEnv(
    String executable,
    List<String> args, {
    String? cwd,
    Map<String, String> env = const <String, String>{},
    Duration? timeout,
    Settle? settle,
  }) => throw UnimplementedError();
}

class _Fake extends AgentctlCommand {
  _Fake() {
    argParser.addOption('since');
  }

  @override
  String get name => 'fake';

  @override
  String get description => 'A fake.';

  @override
  Future<int> run() async {
    arg(0, 'name');
    out.write('since=${argResults!['since']}');
    return 3;
  }
}

class _Gatey extends GateCommand {
  _Gatey(this.ok, Provide<Workspace> workspaceOf)
    : super(workspaceOf: workspaceOf);

  final bool ok;

  @override
  String get name => 'gatey';

  @override
  String get description => 'A gate.';

  @override
  Future<GateResult> gate() async => GateResult(
    'gatey',
    ok: ok,
    summary: 's',
    data: <String, Object?>{'k': 1},
  );
}

void main() {
  late StringBuffer out;
  late MemoryFileStore files;

  setUp(() {
    out = StringBuffer();
    files = MemoryFileStore();
  });

  AgentctlRunner runner({bool ok = true}) => AgentctlRunner(<AgentctlCommand>[
    _Fake(),
    _Gatey(
      ok,
      Provide<Workspace>(() => Workspace('/w', _NoShell(), files: files)),
    ),
  ], out: out);

  Map<String, Object?> errorLine() =>
      jsonDecode(out.toString().trim()) as Map<String, Object?>;

  String firstErrorLine() =>
      (errorLine()['error']! as String).split('\n').first;

  test("an unknown command prints the JSON error 'unknown command \"x\"' "
      'and exits 2 (A3)', () async {
    expect(await runner().dispatch(<String>['x']), 2);
    final Map<String, Object?> line = errorLine();
    expect(line.keys, <String>['gate', 'ok', 'error']);
    expect(line['gate'], 'x');
    expect(line['ok'], false);
    expect(firstErrorLine(), 'unknown command "x"');
  });

  test("a missing positional prints the JSON error '<command>: missing "
      "<name>' and exits 2 (A3)", () async {
    expect(await runner().dispatch(<String>['fake']), 2);
    final Map<String, Object?> line = errorLine();
    expect(line['gate'], 'fake');
    expect(line['ok'], false);
    expect(firstErrorLine(), 'fake: missing <name>');
  });

  test('an unknown flag prints the JSON error naming the option and exits 2 '
      '(A5)', () async {
    expect(await runner().dispatch(<String>['fake', 'x', '--bogus']), 2);
    expect(errorLine()['gate'], 'fake');
    expect(firstErrorLine(), 'fake: Could not find an option named "--bogus".');
  });

  test(
    'a valued option reads the same given as --x=v and as --x v (A5)',
    () async {
      expect(await runner().dispatch(<String>['fake', 'x', '--since=v']), 3);
      expect(out.toString(), 'since=v');
      out.clear();
      expect(await runner().dispatch(<String>['fake', 'x', '--since', 'v']), 3);
      expect(out.toString(), 'since=v');
    },
  );

  test('a gate command prints one JSON line of its result and exits 0 when '
      'ok and 1 when not (A4, A9)', () async {
    expect(await runner().dispatch(<String>['gatey']), 0);
    expect(out.toString(), '{"gate":"gatey","ok":true,"summary":"s","k":1}\n');
    out.clear();
    expect(await runner(ok: false).dispatch(<String>['gatey']), 1);
    expect(out.toString(), '{"gate":"gatey","ok":false,"summary":"s","k":1}\n');
  });

  test('a gate command writes its report only when docs/specs/<topic> exists '
      '(A4)', () async {
    const String report = '.agent/runs/t/gatey.json';
    expect(await runner().dispatch(<String>['gatey', 't']), 0);
    expect(out.toString(), '{"gate":"gatey","ok":true,"summary":"s","k":1}\n');
    expect(files.exists('/w/$report'), isFalse);
    out.clear();

    files.createDir('/w/docs/specs/t');
    expect(await runner().dispatch(<String>['gatey', 't']), 0);
    expect(
      out.toString(),
      '{"gate":"gatey","ok":true,"summary":"s","report":"$report","k":1}\n',
    );
    expect(files.exists('/w/$report'), isTrue);
  });
}
