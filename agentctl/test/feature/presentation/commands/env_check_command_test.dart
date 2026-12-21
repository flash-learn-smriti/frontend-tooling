import 'dart:convert';

import 'package:agentctl/src/feature/domain/local_env.dart'
    show envDir, envGenerated;
import 'package:agentctl/src/feature/presentation/commands/env_check_command.dart';
import 'package:get_it/get_it.dart';
import 'package:test/test.dart';

import '../../../support/command_harness.dart';

const String _kEnvDart = '''
@Envied(path: 'env/.env.dev')
abstract final class Env {
  @EnviedField(varName: 'API_URL', defaultValue: '')
  static const String apiUrl = _Env.apiUrl;

  @EnviedField(varName: 'MAX_REDIRECTS', defaultValue: 5)
  static const int maxRedirects = _Env.maxRedirects;
}
''';

String _generated({
  String from = 'env/.env.dev',
  String apiUrl = 'https://localhost:8443/',
  int maxRedirects = 5,
}) =>
    '''
// generated_from: $from
final class _Env {
  static const String apiUrl = '$apiUrl';

  static const int maxRedirects = $maxRedirects;
}
''';

void main() {
  late CommandHarness harness;

  Map<String, Object?> result() =>
      jsonDecode(harness.out.toString().trim()) as Map<String, Object?>;

  setUp(() {
    harness = CommandHarness();
    harness.files
      ..write('/w/packages/core/lib/src/config/env/env.dart', _kEnvDart)
      ..write(
        '/w/$envDir/.env.dev',
        'API_URL=https://localhost:8443/\nMAX_REDIRECTS=5\n',
      );
  });
  tearDown(GetIt.instance.reset);

  test('env-check is ok when the bake matches the env file', () async {
    harness.files.write('/w/$envGenerated', _generated());

    expect(await harness.dispatch(EnvCheckCommand(), <String>[]), 0);

    expect(result()['ok'], isTrue);
    expect(result()['stale'], isEmpty);
  });

  test('env-check fails on a stale bake and names the key, never the '
      'value', () async {
    harness.files.write(
      '/w/$envGenerated',
      _generated(apiUrl: 'http://localhost:8443/', maxRedirects: 3),
    );

    expect(await harness.dispatch(EnvCheckCommand(), <String>[]), 1);

    expect(result()['ok'], isFalse);
    expect(result()['stale'], <String>['API_URL', 'MAX_REDIRECTS']);
    expect(result()['summary'], contains('STALE'));
    expect(harness.out.toString(), isNot(contains('localhost')));
  });

  test('env-check compares a quoted env value unquoted', () async {
    harness.files
      ..write(
        '/w/$envDir/.env.dev',
        'API_URL="https://localhost:8443/"\nMAX_REDIRECTS=5\n',
      )
      ..write('/w/$envGenerated', _generated());

    expect(await harness.dispatch(EnvCheckCommand(), <String>[]), 0);
  });

  test('env-check reads the env file the bake came from', () async {
    harness.files
      ..write(
        '/w/$envDir/.env.staging',
        'API_URL=https://staging.invalid/\nMAX_REDIRECTS=5\n',
      )
      ..write(
        '/w/$envGenerated',
        _generated(
          from: 'env/.env.staging',
          apiUrl: 'https://staging.invalid/',
        ),
      );

    expect(await harness.dispatch(EnvCheckCommand(), <String>[]), 0);

    expect(result()['env'], 'staging');
  });
}
