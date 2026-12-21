import 'dart:io';

import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/feature/domain/secrets.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io_shell.dart';
import 'package:agentctl/src/workspace/data/system_clock.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/fake_github.dart';

const String _kApiKey = 'phc_FAKE0000apikey00000';
const String _kDsn = 'https://fakedsnvalue000@sentry.invalid/1';
const String _kPem =
    'MIIEvQIBADANBgkqhkiG9w0BAQEFAASCBKcwggSjAgEAAoIBAQC7FAKEFAKE';

void main() {
  late Directory dir;
  late Workspace ws;

  void write(String rel, String content) => ws.write(rel, content);

  setUp(() {
    dir = Directory.systemTemp.createTempSync('agentctl_secrets_');
    ws = Workspace(dir.path, const IoShell(), files: const IoFileStore());
  });
  tearDown(() => dir.deleteSync(recursive: true));

  SecretSet load([
    Map<String, String> environment = const <String, String>{},
  ]) => SecretSet.load(ws, environment: environment);

  group('what is collected', () {
    test('a key named like a secret with a long value', () {
      write('packages/core/env/.env.dev', 'POSTHOG_API_KEY=$_kApiKey\n');
      expect(load().find('x $_kApiKey y'), <String>['POSTHOG_API_KEY']);
    });

    test('not a key whose name does not look like a secret', () {
      write(
        'packages/core/env/.env.dev',
        'API_URL=https://api.example.test/v1\n',
      );
      expect(load().find('https://api.example.test/v1'), isEmpty);
    });

    test('not a value shorter than 12 characters', () {
      write('packages/core/env/.env.dev', 'SHORT_TOKEN=12345678\n');
      expect(load().find('12345678'), isEmpty);
    });

    test('not the value the same key has in .env.example', () {
      write('packages/core/env/.env.dev', 'SENTRY_DSN=$_kDsn\n');
      write('packages/core/env/.env.example', 'SENTRY_DSN=$_kDsn\n');
      expect(load().find(_kDsn), isEmpty);
    });

    test('the key name matches case-insensitively, quotes and export '
        'are stripped', () {
      write(
        'packages/core/env/.env.dev',
        '# a comment\nexport db_password = "$_kApiKey"\n',
      );
      expect(load().find(_kApiKey), <String>['db_password']);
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

    test('nothing without .env.dev, tls/ or secret variables', () {
      final SecretSet set = load();
      expect(set.isEmpty, isTrue);
      expect(set.find(_kApiKey), isEmpty);
      expect(set.redact(_kApiKey), _kApiKey);
    });
  });

  group('find and redact', () {
    setUp(() {
      write(
        'packages/core/env/.env.dev',
        'POSTHOG_API_KEY=$_kApiKey\nSENTRY_DSN=$_kDsn\n',
      );
    });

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
      write(
        'packages/core/env/.env.dev',
        'INNER_TOKEN=$_kApiKey\nOUTER_TOKEN=$_kApiKey-and-more\n',
      );
      final String out = load().redact('x $_kApiKey-and-more y');
      expect(out, isNot(contains('and-more')));
      expect(out, isNot(contains(_kApiKey)));
    });
  });

  group('refreshed', () {
    test('is the same set while .env.dev is unchanged', () {
      write('packages/core/env/.env.dev', 'POSTHOG_API_KEY=$_kApiKey\n');
      final SecretSet set = load();
      expect(identical(set.refreshed(), set), isTrue);
    });

    test('reloads when .env.dev changed', () {
      write('packages/core/env/.env.dev', 'POSTHOG_API_KEY=$_kApiKey\n');
      final SecretSet set = load();
      File('${dir.path}/packages/core/env/.env.dev')
        ..writeAsStringSync('POSTHOG_API_KEY=$_kApiKey-rotated\n')
        ..setLastModifiedSync(DateTime.now().add(const Duration(minutes: 1)));
      final SecretSet next = set.refreshed();
      expect(next.find('$_kApiKey-rotated'), <String>['POSTHOG_API_KEY']);
    });

    test('reloads when .env.dev appears', () {
      final SecretSet set = load();
      write('packages/core/env/.env.dev', 'POSTHOG_API_KEY=$_kApiKey\n');
      expect(set.refreshed().find(_kApiKey), <String>['POSTHOG_API_KEY']);
    });
  });

  group('RedactingGitHub', () {
    late FakeGitHub inner;
    late Ledger ledger;
    late GitHubRepositoryInterface gh;

    setUp(() {
      write('packages/core/env/.env.dev', 'POSTHOG_API_KEY=$_kApiKey\n');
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
      File('${dir.path}/packages/core/env/.env.dev')
        ..writeAsStringSync('POSTHOG_API_KEY=$_kApiKey\nNEW_TOKEN=$_kDsn\n')
        ..setLastModifiedSync(DateTime.now().add(const Duration(minutes: 1)));
      await gh.commentPr(1, 'dsn $_kDsn');
      expect(inner.posted, <String>['dsn [redacted:NEW_TOKEN]']);
    });
  });
}
