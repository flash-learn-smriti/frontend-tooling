import 'dart:io';

import 'package:agentctl/src/agents/domain/brief_fragments.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/workspace/data/host_profile_loader.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/host_tools.dart';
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

    test('lessons and spec templates are relative to the tooling root', () {
      final Directory host = _temp();
      final Directory home = Directory(p.join(host.path, 'tool/agentctl'))
        ..createSync(recursive: true);
      _write(
        host,
        'tool/agentctl/config.yaml',
        'paths:\n  lessons: ../../docs/lessons\n'
            '  spec_templates: ../../docs/_templates\n',
      );
      final HostProfile profile = loadHostProfile(
        hostRoot: host.path,
        agentctlHome: home.path,
      );
      expect(profile.lessonsDir, 'docs/lessons');
      expect(profile.specTemplate, 'docs/_templates/spec_requirements.md');
    });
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
}
