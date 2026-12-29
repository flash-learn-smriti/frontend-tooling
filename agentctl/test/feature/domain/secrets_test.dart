import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/feature/domain/secrets.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/io_shell.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/fake_github.dart';
import '../../support/host_profiles.dart';

const String _kApiKey = 'phc_FAKE0000apikey00000';
const String _kDsn = 'https://fakedsnvalue000@sentry.invalid/1';
const String _kNew = 'tok_FAKE0000newvalue000';
const String _kClaude = 'sk-ant-FAKE0000claude0000';
const String _kPem =
    'MIIEvQIBADANBgkqhkiG9w0BAQEFAASCBKcwggSjAgEAAoIBAQC7FAKEFAKE';
const String _manifestName = 'secretspec.toml';

String _manifest({String extra = ''}) =>
    '''
[project]
name = "demo"
revision = "1.0"

[profiles.default]
API_URL = { description = "Base URL for API requests", required = true }
POSTHOG_API_KEY = { description = "PostHog project API key", required = true }
SENTRY_DSN = { description = "Sentry DSN", required = true }
LOG_LEVEL = { description = "Log level", default = "info" }
POSTHOG_HOST = { description = "PostHog URL", default = "https://us.i.posthog.com" }
GREETING = { description = "Greeting shown at start" }
$extra
[profiles.dev]
LOG_LEVEL = { default = "debug" }
GREETING = { default = "hello there friend" }
''';

class _FakeVault {
  final Map<String, String> values = <String, String>{};
  final List<List<String>> calls = <List<String>>[];
  final List<String> dirs = <String>[];
  int exitCode = 0;
  String? raw;
  Exception? thrown;

  ProcResult call(List<String> args, String workingDirectory) {
    calls.add(args);
    dirs.add(workingDirectory);
    if (thrown != null) {
      throw thrown!;
    }
    if (exitCode != 0) {
      return ProcResult(exitCode, '', 'secretspec: a required key is not set');
    }
    return ProcResult(0, raw ?? jsonEncode(values), '');
  }
}

void main() {
  late Directory dir;
  late Workspace ws;
  late _FakeVault vault;

  void write(String rel, String content) => ws.write(rel, content);
  void writeManifest({String extra = ''}) =>
      write(_manifestName, _manifest(extra: extra));

  setUp(() {
    dir = Directory.systemTemp.createTempSync('agentctl_secrets_');
    ws = Workspace(dir.path, const IoShell(), files: const IoFileStore());
    vault = _FakeVault()
      ..values.addAll(<String, String>{
        'API_URL': 'https://api.example.test/v1',
        'POSTHOG_API_KEY': _kApiKey,
        'SENTRY_DSN': _kDsn,
        'LOG_LEVEL': 'debug',
        'POSTHOG_HOST': 'https://us.i.posthog.com',
        'GREETING': 'hello there friend',
      });
  });
  tearDown(() => dir.deleteSync(recursive: true));

  SecretSet load([
    Map<String, String> environment = const <String, String>{},
  ]) => SecretSet.load(ws, environment: environment, export: vault.call);

  group('what is collected', () {
    test('a key named like a secret with a long value', () {
      writeManifest();
      expect(load().find('x $_kApiKey y'), <String>['POSTHOG_API_KEY']);
    });

    test('a required key without a default, as the vault-only API URL', () {
      writeManifest();
      expect(load().find('https://api.example.test/v1'), <String>['API_URL']);
    });

    test('not a key whose name does not look like a secret and that has a '
        'default', () {
      writeManifest();
      expect(load().find('https://us.i.posthog.com'), isEmpty);
    });

    test('not a value the active profile gives a default for', () {
      writeManifest();
      expect(load().find('hello there friend'), isEmpty);
    });

    test('not a value shorter than 12 characters', () {
      writeManifest(
        extra: 'SHORT_TOKEN = { description = "short", required = true }\n',
      );
      vault.values['SHORT_TOKEN'] = '12345678';
      expect(load().find('12345678'), isEmpty);
    });

    test('a secret-named key with a default is still collected', () {
      writeManifest(
        extra: 'db_password = { description = "db", default = "hunter2hunter2" }\n',
      );
      vault.values['db_password'] = 'hunter2hunter2';
      expect(load().find('pw hunter2hunter2'), <String>['db_password']);
    });

    test('base64 body lines of a TLS private key, by file name', () {
      write(
        'apps/smriti/tls/key.pem',
        '-----BEGIN PRIVATE KEY-----\n$_kPem\n-----END PRIVATE KEY-----\n',
      );
      write(
        'apps/smriti/tls/cert.pem',
        '-----BEGIN CERTIFICATE-----\n${_kPem}CERT\n-----END CERTIFICATE-----\n',
      );
      final SecretSet set = load();
      expect(set.find('line: $_kPem'), <String>['key.pem']);
      expect(set.find('${_kPem}CERT'), <String>['key.pem']);
    });

    test('ANTHROPIC_ and CLAUDE_ variables that look like secrets', () {
      final SecretSet set = load(<String, String>{
        'ANTHROPIC_API_KEY': _kApiKey,
        'CLAUDE_CODE_OAUTH_TOKEN': '$_kApiKey-oauth',
        'ANTHROPIC_BASE_URL': 'https://proxy.example.test/v1',
        'HOME': '/home/someone/longer/than/twelve',
      });
      expect(set.find('$_kApiKey-oauth'), <String>[
        'ANTHROPIC_API_KEY',
        'CLAUDE_CODE_OAUTH_TOKEN',
      ]);
      expect(set.find('https://proxy.example.test/v1'), isEmpty);
      expect(set.find('/home/someone/longer/than/twelve'), isEmpty);
    });

    test('nothing without a manifest, tls/ or secret variables', () {
      final SecretSet set = load();
      expect(set.isEmpty, isTrue);
      expect(set.warning, isNull);
      expect(set.find(_kApiKey), isEmpty);
      expect(set.redact(_kApiKey), _kApiKey);
    });
  });

  group('export from secretspec', () {
    test('exports the active profile once, in the workspace root, with a '
        'reason', () {
      writeManifest();
      final SecretSet set = load();
      expect(vault.calls, hasLength(1));
      final List<String> args = vault.calls.single;
      expect(args, hasLength(7));
      expect(args.sublist(0, 6), <String>[
        'export',
        '-P',
        'dev',
        '--format',
        'json',
        '--reason',
      ]);
      expect(args[6], isNotEmpty);
      expect(vault.dirs.single, dir.path);
      expect(set.warning, isNull);
    });

    test('does not export and warns nothing without a manifest file', () {
      final SecretSet set = load();
      expect(vault.calls, isEmpty);
      expect(set.warning, isNull);
    });

    test('does not export when the host profile names no manifest', () {
      useProfile(const HostProfile(secretsManifest: null));
      writeManifest();
      final SecretSet set = load();
      expect(vault.calls, isEmpty);
      expect(set.warning, isNull);
      expect(set.find(_kApiKey), isEmpty);
    });

    group('when secretspec fails', () {
      setUp(() {
        writeManifest();
        write(
          'apps/smriti/tls/key.pem',
          '-----BEGIN PRIVATE KEY-----\n$_kPem\n-----END PRIVATE KEY-----\n',
        );
      });

      void expectDegraded(SecretSet set) {
        expect(set.find(_kApiKey), isEmpty);
        expect(set.find(_kClaude), <String>['ANTHROPIC_API_KEY']);
        expect(set.find('line: $_kPem'), <String>['key.pem']);
        expect(set.warning, isNotNull);
        expect(set.warning, contains('secretspec'));
        expect(set.warning, isNot(contains(_kApiKey)));
      }

      test('a non-zero exit does not throw and keeps local values', () {
        vault.exitCode = 1;
        late SecretSet set;
        expect(
          () => set = load(<String, String>{'ANTHROPIC_API_KEY': _kClaude}),
          returnsNormally,
        );
        expectDegraded(set);
      });

      test('invalid JSON does not throw and keeps local values', () {
        vault.raw = 'not json {';
        late SecretSet set;
        expect(
          () => set = load(<String, String>{'ANTHROPIC_API_KEY': _kClaude}),
          returnsNormally,
        );
        expectDegraded(set);
      });

      test(
        'a missing secretspec binary does not throw and keeps local values',
        () {
          vault.thrown = const ProcessException('secretspec', <String>[
            'export',
          ], 'No such file or directory');
          late SecretSet set;
          expect(
            () => set = load(<String, String>{'ANTHROPIC_API_KEY': _kClaude}),
            returnsNormally,
          );
          expectDegraded(set);
        },
      );
    });
  });

  group('find and redact', () {
    setUp(writeManifest);

    test('find returns names, never values', () {
      final List<String> names = load().find(
        'a $_kApiKey b $_kDsn c $_kApiKey',
      );
      expect(names, <String>['POSTHOG_API_KEY', 'SENTRY_DSN']);
      expect(names.join(), isNot(contains(_kApiKey)));
    });

    test('redact leaves no value in the output', () {
      final String out = load().redact('a $_kApiKey b $_kDsn c $_kApiKey');
      expect(
        out,
        'a [redacted:POSTHOG_API_KEY] b [redacted:SENTRY_DSN] c '
        '[redacted:POSTHOG_API_KEY]',
      );
    });

    test('redact replaces a longer value before one inside it', () {
      writeManifest(
        extra:
            'INNER_TOKEN = { description = "inner", required = true }\n'
            'OUTER_TOKEN = { description = "outer", required = true }\n',
      );
      vault.values['INNER_TOKEN'] = _kApiKey;
      vault.values['OUTER_TOKEN'] = '$_kApiKey-and-more';
      final String out = load().redact('x $_kApiKey-and-more y');
      expect(out, isNot(contains('and-more')));
      expect(out, isNot(contains(_kApiKey)));
    });
  });

  group('refreshed', () {
    test('is the same set while the manifest is unchanged, without a second '
        'export', () {
      writeManifest();
      final SecretSet set = load();
      expect(identical(set.refreshed(), set), isTrue);
      expect(vault.calls, hasLength(1));
    });

    test('reloads when the manifest changed', () {
      writeManifest();
      final SecretSet set = load();
      writeManifest(extra: '# rotated\n');
      File('${dir.path}/$_manifestName')
          .setLastModifiedSync(DateTime.now().add(const Duration(minutes: 1)));
      vault.values['POSTHOG_API_KEY'] = '$_kApiKey-rotated';
      final SecretSet next = set.refreshed();
      expect(vault.calls, hasLength(2));
      expect(next.find('$_kApiKey-rotated'), <String>['POSTHOG_API_KEY']);
    });

    test('reloads when the manifest appears', () {
      final SecretSet set = load();
      expect(vault.calls, isEmpty);
      writeManifest();
      expect(set.refreshed().find(_kApiKey), <String>['POSTHOG_API_KEY']);
      expect(vault.calls, hasLength(1));
    });
  });

  group('RedactingGitHub', () {
    late FakeGitHub inner;
    late Ledger ledger;
    late GitHubRepositoryInterface gh;

    setUp(() {
      writeManifest();
      inner = FakeGitHub();
      ledger = Ledger(
        '${dir.path}/ledger.jsonl',
        files: const IoFileStore(),
        clock: const SystemClock(),
      );
      gh = RedactingGitHub(inner, load(), ledger);
    });

    test('redacts every write that carries text and records each', () async {
      const String text = 'leak $_kApiKey';
      await gh.createPr(head: 'h', base: 'b', title: text, body: text);
      await gh.editPr(1, body: text);
      await gh.commentPr(1, text);
      await gh.commentIssue(1, text);
      await gh.review(1, text, <ReviewComment>[
        const ReviewComment('a.dart', 1, text),
      ]);
      await gh.createIssue(title: text, body: text);
      await gh.editIssue(99, body: text);
      await gh.closeIssue(99, comment: text);
      await gh.createMilestone('m', description: text);
      await gh.updateMilestone(1, description: text);

      expect(inner.posted, isNotEmpty);
      for (final String t in inner.posted) {
        expect(t, isNot(contains(_kApiKey)));
      }
      expect(inner.posted, contains('leak [redacted:POSTHOG_API_KEY]'));
      final Iterable<Map<String, Object?>> records = ledger.read().where(
        (Map<String, Object?> r) => r['kind'] == 'redacted',
      );
      expect(records, hasLength(10));
      expect(records.first['names'], <String>['POSTHOG_API_KEY']);
      expect(records.first['where'], 'createPr');
      expect(ledger.read().toString(), isNot(contains(_kApiKey)));
    });

    test('text without a secret is sent as it is, with no record', () async {
      await gh.commentPr(1, 'all fine');
      expect(inner.posted, <String>['all fine']);
      expect(ledger.read(), isEmpty);
    });

    test('a secret that appeared after the load is still caught', () async {
      writeManifest(
        extra: 'NEW_TOKEN = { description = "new", required = true }\n',
      );
      File('${dir.path}/$_manifestName')
          .setLastModifiedSync(DateTime.now().add(const Duration(minutes: 1)));
      vault.values['NEW_TOKEN'] = _kNew;
      await gh.commentPr(1, 'new $_kNew');
      expect(inner.posted, <String>['new [redacted:NEW_TOKEN]']);
    });
  });
}
