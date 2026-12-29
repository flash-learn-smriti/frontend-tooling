import 'dart:io';

import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/io_host_environment.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../support/recording_shell.dart';

void main() {
  const MapHostEnvironment host = MapHostEnvironment(<String, String>{
    'XDG_STATE_HOME': '/xdg/state',
    'HOME': '/h',
  });

  test('state base on Windows falls back to LOCALAPPDATA', () {
    expect(
      StatePaths.stateBase(<String, String>{
        'LOCALAPPDATA': r'C:\L',
      }, windows: true),
      r'C:\L',
    );
    expect(
      StatePaths.stateBase(<String, String>{
        'XDG_STATE_HOME': '/x',
        'LOCALAPPDATA': r'C:\L',
      }, windows: true),
      '/x',
    );
    expect(
      StatePaths.stateBase(<String, String>{'HOME': '/h'}, windows: false),
      p.join('/h', '.local', 'state'),
    );
  });

  test('state paths follow the host XDG_STATE_HOME', () {
    expect(
      StatePaths.forTopic('t', host: host, files: const IoFileStore()).dir,
      p.join('/xdg/state', 'agentctl', 't'),
    );
    expect(
      StatePaths.history(host: host),
      p.join('/xdg/state', 'agentctl', 'chain-totals.jsonl'),
    );
    expect(
      StatePaths.sdkManifest('1', host: host),
      p.join('/xdg/state', 'agentctl', 'sdk-manifest-1.json'),
    );
    expect(
      StatePaths.machineLock(host: host),
      p.join('/xdg/state', 'agentctl', 'machine.lock'),
    );
  });

  test('state paths fall back to HOME of the host', () {
    expect(
      p.join(
        StatePaths.stateBase(<String, String>{'HOME': '/h'}, windows: false),
        'agentctl',
        'chain-totals.jsonl',
      ),
      p.join('/h', '.local', 'state', 'agentctl', 'chain-totals.jsonl'),
    );
  });

  test('resolveFlutterSdk reads AGENT_FLUTTER_SDK from the host', () async {
    final String missing = p.join(
      Directory.systemTemp.path,
      'no_such_sdk_host_test',
    );
    await expectLater(
      resolveFlutterSdk(
        RecordingShell(),
        host: MapHostEnvironment(<String, String>{
          'AGENT_FLUTTER_SDK': missing,
        }),
        files: const IoFileStore(),
      ),
      throwsA(
        predicate(
          (Object? e) => e.toString().contains('no_such_sdk_host_test'),
        ),
      ),
    );
  });
}
