import 'dart:io';

import 'package:agentctl/src/agents/domain/brief_fragments.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/data/io/host_profile_loader.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/host_tools.dart';
import 'package:agentctl/src/workspace/domain/platforms.dart';
import 'package:agentctl/src/workspace/domain/protected_paths.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../support/host_profiles.dart';

Directory _temp() {
  final Directory dir = Directory.systemTemp.createTempSync('agentctl_host_');
  addTearDown(() => dir.deleteSync(recursive: true));
  return dir;
}

void _write(Directory root, String rel, String text) {
  File(p.join(root.path, rel))
    ..createSync(recursive: true)
    ..writeAsStringSync(text);
}

void main() {
  group('roots', () {
    test('AGENTCTL_HOME names the tooling root, whatever the host is', () {
      final Directory home = _temp();
      expect(
        resolveAgentctlHome(<String, String>{
          agentctlHomeEnvironment: home.path,
        }),
        home.resolveSymbolicLinksSync(),
      );
    });

    test('without it the tooling root is the package running', () {
      final String home = resolveAgentctlHome(const <String, String>{});
      expect(
        File(p.join(home, 'pubspec.yaml')).readAsStringSync(),
        contains('name: agentctl'),
      );
    });

    test('a tooling root outside the host is absolute, inside is relative', () {
      final Directory host = _temp();
      final Directory outside = _temp();
      _write(host, 'pubspec.yaml', 'name: host\n');
      final Directory inside = Directory(
        p.join(host.path, '.tooling/packages/agentctl'),
      )..createSync(recursive: true);
      expect(
        loadHostProfile(
          hostRoot: host.path,
          agentctlHome: outside.path,
        ).agentctlDir,
        outside.resolveSymbolicLinksSync(),
      );
      expect(
        loadHostProfile(
          hostRoot: host.path,
          agentctlHome: inside.path,
        ).agentctlDir,
        '.tooling/packages/agentctl',
      );
    });

    test('lessons and templates default to host-relative docs folders', () {
      final Directory host = _temp();
      final Directory home = _temp();
      final HostProfile profile = loadHostProfile(
        hostRoot: host.path,
        agentctlHome: home.path,
      );
      expect(profile.lessonsDir, 'docs/lessons');
      expect(profile.specTemplatesDir, 'docs/_templates');
      expect(profile.specTemplate, 'docs/_templates/spec_requirements.md');
    });

    test('lessons_dir and templates_dir come from the host tooling.yaml', () {
      final Directory host = _temp();
      final Directory home = _temp();
      _write(
        host,
        'tooling.yaml',
        'agentctl:\n  lessons_dir: notes/lessons\n'
            '  templates_dir: notes/tpl\n',
      );
      _write(home, 'config.yaml', 'steps_per_day: 10\n');
      final HostProfile profile = loadHostProfile(
        hostRoot: host.path,
        agentctlHome: home.path,
      );
      expect(profile.lessonsDir, 'notes/lessons');
      expect(profile.specTemplate, 'notes/tpl/spec_requirements.md');
    });
  });

  test('external_notes come from the host tooling.yaml, none by default', () {
    final Directory host = _temp();
    final Directory home = _temp();
    HostProfile load() =>
        loadHostProfile(hostRoot: host.path, agentctlHome: home.path);
    expect(load().externalNotes, isEmpty);
    _write(
      host,
      'tooling.yaml',
      'agentctl:\n  external_notes: [planning, lessons/planner]\n',
    );
    expect(load().externalNotes, <String>{'planning', 'lessons/planner'});
  });

  test('agent docs are synced only when the host configures agents_sync', () {
    final Directory host = _temp();
    final Directory home = _temp();
    HostProfile load() =>
        loadHostProfile(hostRoot: host.path, agentctlHome: home.path);
    expect(load().syncsAgentDocs, isFalse);
    _write(host, 'tooling.yaml', 'agents_sync:\n  packages_dir: packages/\n');
    expect(load().syncsAgentDocs, isTrue);
  });

  group('a Dart host', () {
    test('has dart recipes, no codegen and needs no flutter', () {
      final Directory host = _temp();
      _write(host, 'pubspec.yaml', 'name: host\nworkspace: [packages/a]\n');
      _write(host, 'packages/a/pubspec.yaml', 'name: a\n');
      final HostProfile profile = loadHostProfile(
        hostRoot: host.path,
        agentctlHome: host.path,
      );
      useProfile(profile);
      expect(profile.usesFlutter, isFalse);
      expect(profile.commands.deps.toString(), 'dart pub get');
      expect(profile.commands.codegen, isNull);
      expect(profile.commands.format.toString(), 'dart format .');
      expect(requiredTools(), contains('dart'));
      expect(requiredTools(), isNot(contains('flutter')));
      expect(profile.baseBranch, 'dev');
    });

    test('a Flutter host keeps the just recipes and flutter', () {
      final Directory host = _temp();
      _write(host, 'pubspec.yaml', 'name: host\nworkspace: [apps/a]\n');
      _write(
        host,
        'apps/a/pubspec.yaml',
        'name: a\ndependencies:\n  flutter:\n    sdk: flutter\n',
      );
      final HostProfile profile = loadHostProfile(
        hostRoot: host.path,
        agentctlHome: host.path,
      );
      useProfile(profile);
      expect(profile.commands.deps.toString(), 'flutter pub get');
      expect(profile.commands.codegen.toString(), 'just codegen');
      expect(requiredTools(), contains('flutter'));
    });

    test('the briefs name the host recipes and its protected paths', () {
      useProfile(kDartProfile);
      final String rules = groundRules(worktree: '/w', writes: true);
      expect(rules, contains('`dart test`'));
      expect(rules, isNot(contains('just test')));
      expect(rules, contains('`.github`'));
      expect(rules, contains('dart run packages/agentctl/bin/gen.dart'));
    });
  });

  group('tls and secrets keys', () {
    test(
      'the built-in default carries the frontend TLS dir and secretspec',
      () {
        const HostProfile profile = HostProfile();
        expect(profile.tlsDir, 'apps/smriti/tls');
        expect(profile.secretsManifest, 'secretspec.toml');
        expect(profile.secretsProfile, 'dev');
      },
    );

    test('tls_dir and secrets come from the host tooling.yaml', () {
      final Directory host = _temp();
      _write(
        host,
        'tooling.yaml',
        'agentctl:\n  tls_dir: certs/tls\n'
            'secrets:\n  manifest: config/secretspec.toml\n'
            '  profile: staging\n',
      );
      final HostProfile profile = loadHostProfile(
        hostRoot: host.path,
        agentctlHome: host.path,
      );
      expect(profile.tlsDir, 'certs/tls');
      expect(profile.secretsManifest, 'config/secretspec.toml');
      expect(profile.secretsProfile, 'staging');
    });

    test('secrets.profile defaults to dev when only the manifest is set', () {
      final Directory host = _temp();
      _write(host, 'tooling.yaml', 'secrets:\n  manifest: secretspec.toml\n');
      final HostProfile profile = loadHostProfile(
        hostRoot: host.path,
        agentctlHome: host.path,
      );
      expect(profile.secretsManifest, 'secretspec.toml');
      expect(profile.secretsProfile, 'dev');
    });

    test(
      'agentctl.secrets is ignored, secrets are read from the top level',
      () {
        final Directory host = _temp();
        _write(
          host,
          'tooling.yaml',
          'agentctl:\n  secrets:\n    manifest: nested/secretspec.toml\n',
        );
        final HostProfile profile = loadHostProfile(
          hostRoot: host.path,
          agentctlHome: host.path,
        );
        expect(profile.secretsManifest, isNull);
        expect(profile.secretsProfile, isNull);
      },
    );

    test('a profile without the keys has no tls dir and no secrets', () {
      final Directory host = _temp();
      final HostProfile profile = loadHostProfile(
        hostRoot: host.path,
        agentctlHome: host.path,
      );
      expect(profile.tlsDir, isNull);
      expect(profile.secretsManifest, isNull);
      expect(profile.secretsProfile, isNull);
    });

    test('the retired env section is ignored, not an error', () {
      final Directory host = _temp();
      _write(
        host,
        'tooling.yaml',
        'agentctl:\n  env:\n    dir: packages/core/env\n'
            '    tls_dir: apps/smriti/tls\n'
            '  codegen_env: {ENV: dev}\n  base_branch: main\n',
      );
      final HostProfile profile = loadHostProfile(
        hostRoot: host.path,
        agentctlHome: host.path,
      );
      expect(profile.baseBranch, 'main');
      expect(profile.tlsDir, isNull);
      expect(profile.secretsManifest, isNull);
    });
  });

  group('the host section', () {
    test('base branch, recipes and protected paths come from tooling.yaml', () {
      final Directory host = _temp();
      _write(host, 'tooling.yaml', '''
sdk: dart
agentctl:
  base_branch: main
  protected: [ci, docs]
  recipes:
    codegen: dart run build_runner build
    lint: none
''');
      final HostProfile profile = loadHostProfile(
        hostRoot: host.path,
        agentctlHome: host.path,
      );
      expect(profile.baseBranch, 'main');
      expect(profile.protectedPaths, <String>['ci', 'docs']);
      expect(
        profile.commands.codegen.toString(),
        'dart run build_runner build',
      );
      expect(profile.commands.lint, isNull);
    });

    test('feature branches use the configured prefix', () {
      useProfile(kFrontendProfile);
      expect(featureBranch('x'), 'feat-x');
    });

    test('protected paths follow the host; self hosting opens agentctl', () {
      useProfile(kDartProfile);
      expect(isProtectedPath('docs/a.md'), isTrue);
      expect(isProtectedPath('tool/x.dart'), isFalse);
      expect(isProtectedPath('packages/agentctl/lib/a.dart'), isTrue);
      expect(
        isProtectedPath('packages/agentctl/lib/a.dart', selfHosting: true),
        isFalse,
      );
      expect(
        isProtectedPath(
          'packages/agentctl/analysis_options.yaml',
          selfHosting: true,
        ),
        isTrue,
      );
    });
  });

  group('platforms', () {
    const String platforms = '''
agentctl:
  platforms:
    hosts:
      win: {ssh: win, shell: pwsh, dir: Projects/smriti-mono/frontend}
    tests: [win]
    builds:
      - {name: web, run: just build-gate web}
      - {name: windows, host: win, run: just build-gate windows}
    route_walk: {host: win, run: just route-walk}
''';

    test('agentctl.platforms in tooling.yaml is parsed into the profile', () {
      final Directory host = _temp();
      _write(host, 'tooling.yaml', platforms);
      final PlatformsConfig config = loadHostProfile(
        hostRoot: host.path,
        agentctlHome: host.path,
      ).platforms!;

      expect(config.hosts['win']!.shell, RemoteShell.pwsh);
      expect(config.tests, <String>['win']);
      expect(config.testCommand, 'just deps && just codegen && just test');
      expect(config.builds.map((PlatformCommand b) => b.name), <String>[
        'web',
        'windows',
      ]);
      expect(config.builds[1].host?.name, 'win');
      expect(config.routeWalks.single.run, 'just route-walk');
    });

    test('a host without agentctl.platforms has no platforms', () {
      final Directory host = _temp();
      _write(host, 'tooling.yaml', 'agentctl:\n  base_branch: dev\n');
      expect(
        loadHostProfile(hostRoot: host.path, agentctlHome: host.path).platforms,
        isNull,
      );
      expect(const HostProfile().platforms, isNull);
    });

    test('an invalid agentctl.platforms fails the load as a GateError', () {
      final Directory host = _temp();
      _write(
        host,
        'tooling.yaml',
        'agentctl:\n  platforms:\n    hosts: {}\n    tests: [win]\n',
      );
      expect(
        () => loadHostProfile(hostRoot: host.path, agentctlHome: host.path),
        throwsA(isA<GateError>()),
      );
    });
  });
}
