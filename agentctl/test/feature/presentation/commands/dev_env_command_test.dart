import 'dart:convert';

import 'package:agentctl/src/feature/domain/local_env.dart' show envDir;
import 'package:agentctl/src/feature/presentation/commands/dev_env_command.dart';
import 'package:get_it/get_it.dart';
import 'package:test/test.dart';

import '../../../support/command_harness.dart';

void main() {
  late CommandHarness harness;

  Map<String, Object?> result() =>
      jsonDecode(harness.out.toString().trim()) as Map<String, Object?>;

  setUp(() {
    harness = CommandHarness();
    harness.files.write('/w/packages/core/lib/src/config/env/env.dart', '');
  });
  tearDown(GetIt.instance.reset);

  test('dev-env writes .env.dev from .env.example and says dummy values, '
      'no secrets (A18)', () async {
    harness.files.write('/w/$envDir/.env.example', 'API_KEY=...\n');

    expect(await harness.dispatch(DevEnvCommand(), []), 0);

    expect(result()['ok'], isTrue);
    expect(
      result()['summary'],
      '$envDir/.env.dev from .env.example (dummy values, no secrets)',
    );
    expect(harness.files.read('/w/$envDir/.env.dev').isRight(), isTrue);
  });

  test('dev-env leaves an existing .env.dev alone and is ok (A18)', () async {
    harness.files
      ..write('/w/$envDir/.env.example', 'API_KEY=...\n')
      ..write('/w/$envDir/.env.dev', 'API_KEY=real\n');

    expect(await harness.dispatch(DevEnvCommand(), []), 0);

    expect(result()['ok'], isTrue);
    expect(result()['summary'], '$envDir/.env.dev exists, left alone');
    expect(
      harness.files.read('/w/$envDir/.env.dev').toNullable(),
      'API_KEY=real\n',
    );
  });

  test('dev-env without a .env.example is not ok: not written, '
      'no .env.example (A18)', () async {
    expect(await harness.dispatch(DevEnvCommand(), []), 1);

    expect(result()['ok'], isFalse);
    expect(
      result()['summary'],
      '$envDir/.env.dev not written: no .env.example',
    );
    expect(harness.files.read('/w/$envDir/.env.dev').isLeft(), isTrue);
  });
}
