import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import '../support/fixture_host.dart';

class _RecordingFiles implements HostFiles {
  final List<String> paths = <String>[];

  @override
  File file(String path) {
    paths.add(path);
    return const IoHostFiles().file(path);
  }

  @override
  Directory directory(String path) {
    paths.add(path);
    return const IoHostFiles().directory(path);
  }
}

void main() {
  tearDown(HostLayout.reset);

  group('HostConfig.parse', () {
    test('an empty document has no settings', () {
      final HostConfig c = HostConfig.parse('');
      expect(c.sdk, HostSdk.dart);
      expect(c.memberRoots, isNull);
      expect(c.secretsManifest, isNull);
      expect(c.secretsOutDir, isNull);
      expect(c.analytics, isNull);
      expect(c.agentsSync, isNull);
      expect(c.timings, isNull);
      expect(c.lint.checks, isEmpty);
      expect(c.lint.featureAnatomy, isNull);
      expect(c.lint.uiConfig, isNull);
      expect(c.lint.pureEntry, isNull);
    });

    test('reads every top-level key', () {
      final HostConfig c = kFixtureHost;
      expect(c.sdk, HostSdk.flutter);
      expect(c.memberRoots, <String>['apps/', 'packages/', 'tool/']);
      expect(c.secretsManifest, 'secretspec.toml');
      expect(c.secretsOutDir, 'packages/core/env');
      expect(c.analytics!.app, 'apps/demo');
      expect(c.analytics!.catalogueTest, 'test/analytics/catalogue_test.dart');
      expect(c.agentsSync!.packagesDir, 'packages/');
      expect(c.agentsSync!.designDir, 'packages/design');
      expect(c.timings, 'tool/ws_runner/timings.json');
    });

    test('reads the secrets section and ignores codegen.env_dir', () {
      final HostConfig c = HostConfig.parse(
        'codegen:\n  env_dir: packages/core/env\n'
        'secrets: {manifest: secretspec.toml, out_dir: build/env}\n',
      );
      expect(c.codegenCwdMember, isNull);
      expect(c.secretsManifest, 'secretspec.toml');
      expect(c.secretsOutDir, 'build/env');
    });

    test('reads the lint section', () {
      final LintConfig l = fixtureLint;
      expect(l.checks.map((LintCheck c) => c.name), <String>[
        'boundaries',
        'motion',
      ]);
      expect(l.checks.first.executable, './tool/check_boundaries.sh');
      expect(l.checks.last.executable, 'just');
      expect(l.checks.last.arguments, <String>['motion-check']);
      expect(l.featureAnatomy!.glob, 'packages/feature_*');
      expect(l.uiConfig!.className, 'UiConfig');
      expect(l.l10nAppFile, 'apps/demo/lib/app/demo_app.dart');
      expect(l.testSupport, 'packages/test_support');
      expect(l.pureEntry!.pureRoots, <String>['tool/']);
      expect(l.promptDir, 'tool/agentctl/prompts/');
      expect(l.designWidgets, 'packages/design/lib/src/widgets/');
      expect(l.notificationBypass!.owners, hasLength(2));
      expect(l.rawExceptionExempt, hasLength(2));
      expect(l.narrowEntryBarrels, <String>[
        'package:core/core.dart',
        'package:design/design.dart',
      ]);
      expect(l.ioNativeOnly, <String>{'test_support'});
      expect(l.analysisIncludeExempt, <String>['tool/self']);
    });

    test('a pure root and a package dir get a trailing slash', () {
      final HostConfig c = HostConfig.parse(
        'agents_sync: {packages_dir: packages}\n'
        'lint: {pure_entry: {pure_roots: [tool]}}\n',
      );
      expect(c.agentsSync!.packagesDir, 'packages/');
      expect(c.lint.pureEntry!.pureRoots, <String>['tool/']);
    });

    test('lint.disabled matches an id with or without its prefix', () {
      final LintConfig l = HostConfig.parse(
        'lint: {disabled: [smriti/clock, comments]}\n',
      ).lint;
      expect(l.isDisabled('smriti/clock'), isTrue);
      expect(l.isDisabled('smriti/comments'), isTrue);
      expect(l.isDisabled('smriti/enum-suffix'), isFalse);
    });

    test('a check takes a string or a list command', () {
      final LintConfig l = HostConfig.parse(
        'lint:\n  checks:\n'
        '    - {name: a, command: ./x.sh --flag}\n'
        '    - {name: b, command: [y, "z w"]}\n',
      ).lint;
      expect(l.checks[0].arguments, <String>['--flag']);
      expect(l.checks[1].arguments, <String>['z w']);
    });

    test('rejects a bad sdk, a missing required key and a wrong type', () {
      expect(() => HostConfig.parse('sdk: java\n'), throwsFormatException);
      expect(
        () => HostConfig.parse('analytics: {catalogue: a.json}\n'),
        throwsFormatException,
      );
      expect(() => HostConfig.parse('lint: [a]\n'), throwsFormatException);
      expect(
        () => HostConfig.parse('lint: {checks: [{name: a}]}\n'),
        throwsFormatException,
      );
    });
  });

  group('HostConfig.parse branches', () {
    test('a YAML syntax error is a FormatException naming the file', () {
      expect(
        () => HostConfig.parse('a: b: c\n'),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            startsWith('tooling.yaml: '),
          ),
        ),
      );
    });

    test('a missing sdk falls back to the root pubspec', () {
      final Directory dir = Directory.systemTemp.createTempSync('host_sdk');
      addTearDown(() => dir.deleteSync(recursive: true));
      File('${dir.path}/pubspec.yaml').writeAsStringSync(
        'name: w\ndependencies:\n  flutter:\n    sdk: flutter\n',
      );
      expect(
        HostConfig.parse('lint: {}\n', root: dir.path).sdk,
        HostSdk.flutter,
      );
    });

    test('codegen.cwd_member and agents_sync.design_dir are optional', () {
      final HostConfig c = HostConfig.parse(
        'codegen: {cwd_member: apps/demo}\n'
        'agents_sync: {packages_dir: packages/}\n',
      );
      expect(c.codegenCwdMember, 'apps/demo');
      expect(c.agentsSync!.packagesDir, 'packages/');
      expect(c.agentsSync!.designDir, isNull);
    });

    test('analytics.catalogue_test defaults when absent', () {
      final AnalyticsConfig a = HostConfig.parse(
        'analytics: {catalogue: a.json, frozen: f.json, app: apps/demo}\n',
      ).analytics!;
      expect(a.catalogue, 'a.json');
      expect(a.frozen, 'f.json');
      expect(a.app, 'apps/demo');
      expect(
        a.catalogueTest,
        'test/app/analytics/analytics_catalogue_test.dart',
      );
    });

    test('a lint section with no keys has every default', () {
      final LintConfig l = HostConfig.parse('lint: {}\n').lint;
      expect(l.checks, isEmpty);
      expect(l.disabled, isEmpty);
      expect(l.designWidgets, isNull);
      expect(l.featureAnatomy, isNull);
      expect(l.uiConfig, isNull);
      expect(l.l10nAppFile, isNull);
      expect(l.testSupport, isNull);
      expect(l.pureEntry, isNull);
      expect(l.promptDir, isNull);
      expect(l.toolOnlyDependencies, isEmpty);
      expect(l.notificationBypass, isNull);
      expect(l.rawExceptionExempt, isEmpty);
      expect(l.narrowEntryBarrels, isEmpty);
      expect(l.ioNativeOnly, isEmpty);
      expect(l.analysisIncludeExempt, isEmpty);
    });

    test('a present section without its list keys gives empty lists', () {
      final LintConfig l = HostConfig.parse(
        'lint:\n'
        '  unused_dependency: {}\n'
        '  io_conditional: {}\n'
        '  raw_exception: {}\n'
        '  pure_entry: {entry_points: [a.dart]}\n',
      ).lint;
      expect(l.toolOnlyDependencies, isEmpty);
      expect(l.ioNativeOnly, isEmpty);
      expect(l.rawExceptionExempt, isEmpty);
      expect(l.pureEntry!.entryPoints, <String>['a.dart']);
      expect(l.pureEntry!.pureRoots, isEmpty);
    });

    test('a missing required lint key names its section', () {
      expect(
        () => HostConfig.parse(
          'lint: {notification_bypass: {owners: [a], repository_class: R, '
          'notifier: N}}\n',
        ),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            'tooling.yaml: lint.notification_bypass.overlay_class is required',
          ),
        ),
      );
    });

    test('a check needs a command that starts with a word', () {
      for (final String yaml in <String>[
        'lint: {checks: [{name: a, command: []}]}\n',
        'lint: {checks: [{name: a, command: "   "}]}\n',
        'lint: {checks: [{name: a, command: 5}]}\n',
      ]) {
        expect(
          () => HostConfig.parse(yaml),
          throwsA(
            isA<FormatException>().having(
              (FormatException e) => e.message,
              'message',
              'tooling.yaml: lint.checks `a` needs a command',
            ),
          ),
          reason: yaml,
        );
      }
    });

    test('wrong-type values name the key they are about', () {
      expect(
        () => HostConfig.parse('sdk: java\n'),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            'tooling.yaml: sdk is flutter or dart',
          ),
        ),
      );
      expect(
        () => HostConfig.parse('timings: [a]\n'),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            'tooling.yaml: timings is text',
          ),
        ),
      );
      expect(
        () => HostConfig.parse('lint: [a]\n'),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            'tooling.yaml: lint is a map',
          ),
        ),
      );
    });
  });

  group('sdk detection', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('host_detect'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('a flutter root pubspec without a workspace is flutter', () {
      File('${dir.path}/pubspec.yaml').writeAsStringSync(
        'name: w\ndependencies:\n  flutter:\n    sdk: flutter\n',
      );
      expect(HostConfig.parse('', root: dir.path).sdk, HostSdk.flutter);
    });

    test('a workspace member without a pubspec is ignored', () {
      File('${dir.path}/pubspec.yaml')
          .writeAsStringSync('name: w\nworkspace:\n  - packages/missing\n');
      expect(HostConfig.parse('', root: dir.path).sdk, HostSdk.dart);
    });

    test('a workspace that is not a list is ignored', () {
      File('${dir.path}/pubspec.yaml')
          .writeAsStringSync('name: w\nworkspace: packages/a\n');
      expect(HostConfig.parse('', root: dir.path).sdk, HostSdk.dart);
    });

    test('a malformed root pubspec is dart', () {
      File('${dir.path}/pubspec.yaml').writeAsStringSync('name: [\n');
      expect(HostConfig.parse('', root: dir.path).sdk, HostSdk.dart);
    });
  });

  group('HostConfig.load', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('host_config'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('reads tooling.yaml at the root', () {
      File('${dir.path}/tooling.yaml')
          .writeAsStringSync('timings: t.json\ncritical_operations: c.json\n');
      final HostConfig c = HostConfig.load(dir.path);
      expect(c.timings, 't.json');
      expect(c.criticalOperations, 'c.json');
      expect(c.root, dir.path);
      expect(c.resolve('t.json'), p.join(dir.path, 't.json'));
    });

    test('reads tooling.yaml through the injected HostFiles', () {
      final _RecordingFiles files = _RecordingFiles();
      File('${dir.path}/tooling.yaml').writeAsStringSync('timings: t.json\n');
      expect(HostConfig.load(dir.path, files: files).timings, 't.json');
      expect(files.paths, contains(p.join(dir.path, 'tooling.yaml')));
    });

    test('without the file everything is absent', () {
      final HostConfig c = HostConfig.load(dir.path);
      expect(c.timings, isNull);
      expect(c.lint.featureAnatomy, isNull);
      expect(c.sdk, HostSdk.dart);
    });

    test('the sdk defaults to flutter when a workspace member uses it', () {
      File('${dir.path}/pubspec.yaml')
          .writeAsStringSync('name: w\nworkspace:\n  - packages/a\n');
      File('${dir.path}/packages/a/pubspec.yaml')
        ..createSync(recursive: true)
        ..writeAsStringSync(
          'name: a\ndependencies:\n  flutter:\n    sdk: flutter\n',
        );
      expect(HostConfig.load(dir.path).sdk, HostSdk.flutter);
    });

    test('an explicit sdk wins over detection', () {
      File('${dir.path}/pubspec.yaml').writeAsStringSync('name: w\n');
      File('${dir.path}/tooling.yaml').writeAsStringSync('sdk: flutter\n');
      expect(HostConfig.load(dir.path).sdk, HostSdk.flutter);
    });
  });

  group('HostLayout', () {
    test('applyLayout sets the member roots and design widgets', () {
      kFixtureHost.applyLayout();
      expect(HostLayout.memberRoots, <String>['apps/', 'packages/', 'tool/']);
      expect(HostLayout.codeRoots, <String>['apps/', 'packages/']);
      expect(isUiSource('packages/design/lib/src/widgets/a.dart'), isTrue);
      expect(memberDir('tool/x/lib/a.dart'), 'tool/x');
    });

    test('without a config the defaults are apps/ and packages/', () {
      HostConfig.empty.applyLayout();
      expect(HostLayout.memberRoots, <String>['apps/', 'packages/']);
      expect(memberDir('tool/x/lib/a.dart'), isNull);
      expect(isUiSource('packages/design/lib/src/widgets/a.dart'), isFalse);
    });

    test('other roots rename what counts as a member', () {
      HostConfig.parse('app_roots: [bins/]\npackage_roots: [libs/]\n')
          .applyLayout();
      expect(memberDir('libs/a/lib/b.dart'), 'libs/a');
      expect(memberDir('packages/a/lib/b.dart'), isNull);
      expect(isAppLibSource('bins/x/lib/a.dart'), isTrue);
      expect(isAppLibSource('apps/x/lib/a.dart'), isFalse);
    });
  });

  group('members at the host root', () {
    test('are matched only when the host lists the empty root', () {
      final RegExp before = HostLayout.anyMember(r'lib/.+\.dart$');
      expect(before.hasMatch('agentctl/lib/a.dart'), isFalse);
      expect(before.hasMatch('tool/agentctl/lib/a.dart'), isTrue);

      HostLayout.apply(memberRoots: <String>['']);

      final RegExp after = HostLayout.anyMember(r'lib/.+\.dart$');
      expect(after.firstMatch('agentctl/lib/a.dart')!.group(1), 'agentctl');
      expect(
        after.firstMatch('packages/core/lib/a.dart')!.group(1),
        'packages/core',
      );
      expect(after.hasMatch('a.dart'), isFalse);
    });

    test('get the test rules but not the app rules', () {
      HostLayout.apply(memberRoots: <String>['']);
      expect(isTestSource('agentctl/test/a_test.dart'), isTrue);
      expect(HostLayout.appLib.hasMatch('agentctl/lib/a.dart'), isFalse);
    });
  });

  group('rules need their setting', () {
    const Map<String, String> sources = <String, String>{
      'packages/feature_a/pubspec.yaml': 'name: feature_a\n',
      'packages/feature_a/lib/feature_a.dart': '',
    };

    test('a rule built without its config checks nothing', () {
      expect(
        FeatureAnatomyRule().appliesTo('packages/feature_a/pubspec.yaml'),
        isFalse,
      );
      expect(UiConfigSharedRule().appliesTo('packages/a/lib/a.dart'), isFalse);
      expect(UiConfigLocalRule().appliesTo('packages/a/lib/a.dart'), isFalse);
      expect(
        DuplicateTestDoubleRule().appliesTo('packages/a/test/a_test.dart'),
        isFalse,
      );
      expect(PureEntryRule().appliesTo('tool/a/lib/a.dart'), isFalse);
      expect(
        NotificationBypassRule().appliesTo('packages/a/lib/a.dart'),
        isFalse,
      );
      expect(
        LintEngine(<LintRule>[FeatureAnatomyRule()]).run(sources),
        isEmpty,
      );
    });

    test('the default rules with an empty host report no feature gaps', () {
      final LintEngine engine = LintEngine(defaultLintRules());
      expect(
        engine
            .run(sources)
            .where((LintViolation v) => v.rule == 'smriti/feature-anatomy'),
        isEmpty,
      );
    });

    test('the same rule with the host config reports the gaps', () {
      final LintEngine engine = LintEngine(
        defaultLintRules(config: kFixtureHost),
      );
      expect(
        engine
            .run(sources)
            .where((LintViolation v) => v.rule == 'smriti/feature-anatomy'),
        isNotEmpty,
      );
    });

    test('defaultLintRules keeps every id whatever the config', () {
      final List<String> withHost = defaultLintRules(config: kFixtureHost)
          .map((LintRule r) => r.id)
          .toList();
      expect(withHost, hasLength(defaultLintRules().length));
      expect(withHost, contains('smriti/feature-anatomy'));
      expect(withHost, contains('smriti/pure-entry'));
    });

    test('the prompt-stub change rule is off without a prompt dir', () {
      expect(
        PromptStubRule().check(
          const ChangeSet(base: 'b', files: <FileChange>[]),
        ),
        isEmpty,
      );
    });
  });

  group('runLint', () {
    late Directory dir;
    setUp(() {
      dir = Directory.systemTemp.createTempSync('host_lint');
      File('${dir.path}/pubspec.yaml')
          .writeAsStringSync('name: w\nworkspace:\n  - packages/a\n');
      File('${dir.path}/packages/a/pubspec.yaml')
        ..createSync(recursive: true)
        ..writeAsStringSync('name: a\n');
      File('${dir.path}/packages/a/lib/a.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync('final DateTime now = DateTime.now();\n');
    });
    tearDown(() => dir.deleteSync(recursive: true));

    test('lint.disabled removes a rule from the run', () async {
      final StringBuffer enabled = StringBuffer();
      final StringBuffer disabled = StringBuffer();
      await runLint(
        dir.path,
        runner: _OkRunner(),
        out: enabled,
        changeRules: () => const <ChangeRule>[],
        host: HostConfig.parse('', root: dir.path),
        rules: () => <LintRule>[const ClockRule()],
      );
      await runLint(
        dir.path,
        runner: _OkRunner(),
        out: disabled,
        changeRules: () => const <ChangeRule>[],
        host: HostConfig.parse('lint: {disabled: [clock]}\n', root: dir.path),
        rules: () => <LintRule>[const ClockRule()],
      );
      expect(enabled.toString(), contains('LINT FAILED: smriti/clock'));
      expect(disabled.toString(), contains('LINT PASSED'));
    });

    test('the analyze job and the host checks come from the config', () async {
      final _OkRunner runner = _OkRunner();
      await runLint(
        dir.path,
        runner: runner,
        out: StringBuffer(),
        changeRules: () => const <ChangeRule>[],
        host: HostConfig.parse(
          'lint:\n  checks:\n    - {name: boundaries, command: ./b.sh}\n',
          root: dir.path,
        ),
        rules: () => const <LintRule>[],
      );
      final List<String> calls = runner.calls;
      expect(
        calls,
        contains('dart analyze --fatal-infos --fatal-warnings packages/a'),
      );
      expect(calls, contains('./b.sh '));
    });
  });
}

class _OkRunner implements ProcessRunner {
  _OkRunner();

  final List<String> calls = <String>[];

  @override
  Future<ProcessOutput> run(
    String executable,
    List<String> arguments, {
    required String workingDirectory,
    Map<String, String>? environment,
  }) async {
    calls.add('$executable ${arguments.join(' ')}');
    return const ProcessOutput(0, '');
  }
}
