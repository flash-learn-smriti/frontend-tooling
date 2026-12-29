import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/agents/domain/agent_settings.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../support/host_profiles.dart';

const SandboxLayout _layout = SandboxLayout(
  worktree: '/w/t',
  gitCommonDir: '/w/.git/modules/t',
  sdk: '/sdk',
  home: '/h',
);

Map<String, Object?> _settings(
  String roleName, {
  SandboxLayout layout = _layout,
}) => jsonDecode(
  jsonEncode(
    agentSettings(
      layout,
      role(roleName),
      tooling: '/state/tooling',
      files: const IoFileStore(),
    ),
  ),
) as Map<String, Object?>;

Map<String, Object?> _sandboxFs(Map<String, Object?> s) =>
    (s['sandbox']! as Map<String, Object?>)['filesystem']!
        as Map<String, Object?>;

void main() {
  test('a writer may edit and write the worktree, and nothing else (A10)', () {
    final Map<String, Object?> perms =
        _settings('implementer')['permissions']! as Map<String, Object?>;
    expect(perms['allow'], <String>[
      'Edit(//w/t/**)',
      'Write(//w/t/**)',
      'Read(//w/t/**)',
      'Glob',
      'Grep',
    ]);
  });

  test('a read-only role gets read, glob and grep only (A10)', () {
    final Map<String, Object?> perms =
        _settings('skeptic')['permissions']! as Map<String, Object?>;
    expect(perms['allow'], <String>['Read(//w/t/**)', 'Glob', 'Grep']);
  });

  test(
    'a writer may write its caches and nothing else under the SDK (A10)',
    () {
      expect(_sandboxFs(_settings('implementer'))['allowWrite'], <String>[
        '/sdk',
        '/h/.dartServer',
        '/h/.dart-tool',
        '/h/.config/flutter',
      ]);
    },
  );

  test('a read-only role gets no write allowance and the worktree is denied last (A10)', () {
    final Map<String, Object?> fs = _sandboxFs(_settings('skeptic'));
    expect(fs['allowWrite'], <String>[]);
    expect((fs['denyWrite']! as List<Object?>).last, '/w/t');
  });

  test('a writer does not deny the worktree as a whole (A10)', () {
    expect(
      _sandboxFs(_settings('implementer'))['denyWrite'],
      isNot(contains('/w/t')),
    );
  });

  test('reads are allowed in the worktree, git dir and pub cache, with no host sockets (A10)', () {
    final Map<String, Object?> fs = _sandboxFs(_settings('implementer'));
    expect(fs['allowRead'], <String>[
      '/w/t',
      '/w/.git/modules/t',
      '/h/.pub-cache',
    ]);
    expect(fs['denyRead'], <String>[
      '~/',
      '/w/t/**/.env.prod',
      '/w/t/**/.env.staging',
    ]);
  });

  test('host sockets are listed in denyRead before the env files (A10)', () {
    const SandboxLayout withSockets = SandboxLayout(
      worktree: '/w/t',
      gitCommonDir: '/w/.git/modules/t',
      sdk: '/sdk',
      home: '/h',
      hostSockets: <String>['/run/dbus'],
    );
    expect(
      _sandboxFs(_settings('implementer', layout: withSockets))['denyRead'],
      <String>['~/', '/run/dbus', '/w/t/**/.env.prod', '/w/t/**/.env.staging'],
    );
  });

  test('the toolchain write denies skip sdk bin and bin/cache but keep their children (A10)', () {
    const SandboxLayout sdkLayout = SandboxLayout(
      worktree: '/w/t',
      gitCommonDir: '/w/.git/modules/t',
      sdk: '/sdk',
      home: '/h',
      sdkEntries: <String>['bin', 'bin/cache', 'dev'],
    );
    final List<Object?> denies =
        _sandboxFs(_settings('implementer', layout: sdkLayout))['denyWrite']!
            as List<Object?>;
    expect(denies, contains('/sdk/dev'));
    expect(denies, isNot(contains('/sdk/bin')));
    expect(denies, isNot(contains('/sdk/bin/cache')));
    expect(denies, contains('/sdk/bin/cache/dart-sdk'));
    expect(denies, contains('/sdk/.git'));
    expect(denies, contains('/sdk/packages'));
  });

  test(
    'network has no allowed domains and blocks unix sockets by default (A10)',
    () {
      final Map<String, Object?> network =
          (_settings('implementer')['sandbox']!
                  as Map<String, Object?>)['network']!
              as Map<String, Object?>;
      expect(network, <String, Object?>{
        'allowedDomains': <String>[],
        'strictAllowlist': true,
        'allowAllUnixSockets': false,
      });
    },
  );

  test('the plugin list disables the Dart language server (A10)', () {
    expect(_settings('implementer')['enabledPlugins'], <String, Object?>{
      'dart-lsp@smriti': false,
    });
  });

  test(
    'a writer gets the three edit-time hooks and the post-edit timeout (A10)',
    () {
      final Map<String, Object?> hooks =
          _settings('implementer')['hooks']! as Map<String, Object?>;
      final List<Object?> pre = hooks['PreToolUse']! as List<Object?>;
      expect(
        pre
            .map((Object? m) => (m! as Map<String, Object?>)['matcher'])
            .toList(),
        <String>['Bash', 'Read', 'Edit|Write|MultiEdit|NotebookEdit'],
      );
      expect(hooks['PostToolUse'], <Object?>[
        <String, Object?>{
          'matcher': 'Edit|Write|MultiEdit',
          'hooks': <Object?>[
            <String, Object?>{
              'type': 'command',
              'command': '"/state/tooling/post_edit.sh"',
              'timeout': 300,
            },
          ],
        },
      ]);
    },
  );

  test('a read-only role gets only the bash and read hooks (A10)', () {
    final Map<String, Object?> hooks =
        _settings('skeptic')['hooks']! as Map<String, Object?>;
    final List<Object?> pre = hooks['PreToolUse']! as List<Object?>;
    expect(
      pre.map((Object? m) => (m! as Map<String, Object?>)['matcher']).toList(),
      <String>['Bash', 'Read'],
    );
    expect(hooks.keys, <String>['SessionStart', 'PreToolUse']);
  });

  test('a writer may not read its own run records (A10)', () {
    final Map<String, Object?> perms =
        _settings('implementer')['permissions']! as Map<String, Object?>;
    expect(perms['deny'], contains('Read(//w/t/.agent/runs/**)'));
    final Map<String, Object?> readerPerms =
        _settings('skeptic')['permissions']! as Map<String, Object?>;
    expect(readerPerms['deny'], isNot(contains('Read(//w/t/.agent/runs/**)')));
  });

  test('the analysis options stay write-denied for every role (A10)', () {
    for (final String name in <String>['implementer', 'skeptic']) {
      final Map<String, Object?> perms =
          _settings(name)['permissions']! as Map<String, Object?>;
      expect(
        perms['deny'],
        contains('Edit(//w/t/**/analysis_options.yaml)'),
        reason: name,
      );
      expect(
        perms['deny'],
        contains('Write(//w/t/**/analysis_options.yaml)'),
        reason: name,
      );
    }
  });

  group('tooling outside the worktree', () {
    List<Object?> allowRead(String roleName) =>
        _sandboxFs(_settings(roleName))['allowRead']! as List<Object?>;

    test('an absolute tooling dir outside the worktree is readable with its ws_runner sibling (A10)', () {
      useProfile(const HostProfile(agentctlDir: '/opt/agentctl'));
      expect(allowRead('implementer'), <Object?>[
        '/w/t',
        '/w/.git/modules/t',
        '/h/.pub-cache',
        '/opt/agentctl',
        '/opt/ws_runner',
      ]);
    });

    test('a read-only role gets the same outside tooling read and no write allowance (A10)', () {
      useProfile(const HostProfile(agentctlDir: '/opt/agentctl'));
      final Map<String, Object?> fs = _sandboxFs(_settings('skeptic'));
      expect(fs['allowRead'], <Object?>[
        '/w/t',
        '/w/.git/modules/t',
        '/h/.pub-cache',
        '/opt/agentctl',
        '/opt/ws_runner',
      ]);
      expect(fs['allowWrite'], <Object?>[]);
      expect((fs['denyWrite']! as List<Object?>).last, '/w/t');
    });

    test('outside tooling adds no allow or deny permission entries (A10)', () {
      useProfile(const HostProfile(agentctlDir: '/opt/agentctl'));
      final Map<String, Object?> writer =
          _settings('implementer')['permissions']! as Map<String, Object?>;
      expect(writer['allow'], <Object?>[
        'Edit(//w/t/**)',
        'Write(//w/t/**)',
        'Read(//w/t/**)',
        'Glob',
        'Grep',
      ]);
      expect(
        (writer['deny']! as List<Object?>).where(
          (Object? d) => '$d'.contains('/opt'),
        ),
        isEmpty,
      );
      final Map<String, Object?> reader =
          _settings('skeptic')['permissions']! as Map<String, Object?>;
      expect(reader['allow'], <Object?>['Read(//w/t/**)', 'Glob', 'Grep']);
      expect(
        (reader['deny']! as List<Object?>).where(
          (Object? d) => '$d'.contains('/opt'),
        ),
        isEmpty,
      );
    });

    test(
      'outside tooling adds no sandbox deny entries for either role (A10)',
      () {
        useProfile(const HostProfile(agentctlDir: '/opt/agentctl'));
        for (final String name in <String>['implementer', 'skeptic']) {
          final Map<String, Object?> fs = _sandboxFs(_settings(name));
          expect(
            (fs['denyRead']! as List<Object?>).where(
              (Object? d) => '$d'.contains('/opt'),
            ),
            isEmpty,
            reason: name,
          );
          expect(
            (fs['denyWrite']! as List<Object?>).where(
              (Object? d) => '$d'.contains('/opt'),
            ),
            isEmpty,
            reason: name,
          );
        }
      },
    );

    test('a relative tooling dir, as in the host checkout, adds no outside read (A10)', () {
      useProfile(const HostProfile());
      expect(allowRead('implementer'), <Object?>[
        '/w/t',
        '/w/.git/modules/t',
        '/h/.pub-cache',
      ]);
    });

    test('a tooling dir inside the worktree adds no outside read (A10)', () {
      useProfile(const HostProfile(agentctlDir: '/w/t/tool/agentctl'));
      expect(allowRead('implementer'), <Object?>[
        '/w/t',
        '/w/.git/modules/t',
        '/h/.pub-cache',
      ]);
      expect(allowRead('skeptic'), <Object?>[
        '/w/t',
        '/w/.git/modules/t',
        '/h/.pub-cache',
      ]);
    });
  });

  group('listSdkEntries', () {
    late Directory tmp;

    setUp(() {
      tmp = Directory.systemTemp.createTempSync('agentctl_sdk_entries_');
    });

    tearDown(() => tmp.deleteSync(recursive: true));

    test('lists top-level entries and bin entries, sorted, relative to the SDK (A10)', () {
      final String sdk = p.join(tmp.path, 'sdk');
      Directory(p.join(sdk, 'bin')).createSync(recursive: true);
      File(p.join(sdk, 'b')).writeAsStringSync('');
      File(p.join(sdk, 'a')).writeAsStringSync('');
      File(p.join(sdk, 'bin', 'flutter')).writeAsStringSync('');
      File(p.join(sdk, 'bin', 'dart')).writeAsStringSync('');

      expect(listSdkEntries(sdk, files: const IoFileStore()), <String>[
        'a',
        'b',
        'bin',
        'bin/dart',
        'bin/flutter',
      ]);
    });

    test('a missing SDK has no entries (A10)', () {
      expect(
        listSdkEntries(p.join(tmp.path, 'absent'), files: const IoFileStore()),
        isEmpty,
      );
    });
  });
}
