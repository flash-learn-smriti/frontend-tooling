import 'package:ws_runner/ws_runner.dart';

const String kFixtureHostYaml = '''
sdk: flutter
app_roots: [apps/]
package_roots: [packages/]
member_roots: [apps/, packages/, tool/]
codegen:
secrets:
  manifest: secretspec.toml
  out_dir: packages/core/env
analytics:
  catalogue: apps/demo/test/analytics/catalogue.json
  frozen: tool/analytics/frozen.json
  app: apps/demo
  catalogue_test: test/analytics/catalogue_test.dart
agents_sync:
  packages_dir: packages/
  design_dir: packages/design
timings: tool/ws_runner/timings.json
lint:
  checks:
    - name: boundaries
      command: ./tool/check_boundaries.sh
    - name: motion
      command: [just, motion-check]
  design_widgets: packages/design/lib/src/widgets/
  feature_anatomy:
    glob: packages/feature_*
    required_files:
      - AGENTS.md
      - analysis_options.yaml
      - lib/{package}.dart
      - lib/di/configure_dependencies.dart
      - lib/l10n/{feature}_en.arb
      - lib/l10n/{feature}_bn.arb
      - lib/src/{feature}_scope.dart
    scope_file: lib/src/{feature}_scope.dart
  ui_config:
    file: packages/core/lib/src/config/ui_config.dart
    class: UiConfig
  l10n_delegates:
    app_file: apps/demo/lib/app/demo_app.dart
  duplicate_test_double:
    package: packages/test_support
  pure_entry:
    entry_points: [packages/core/lib/pure.dart]
    pure_roots: [tool/]
  prompt_stub:
    dir: tool/agentctl/prompts/
  unused_dependency:
    tool_only:
      - freezed
      - json_serializable
      - drift_dev
      - flutter_launcher_icons
      - flutter_native_splash
      - msix
      - sqlite3_flutter_libs
      - sqlcipher_flutter_libs
      - cupertino_icons
      - intl
      - protoc_plugin
  notification_bypass:
    owners: [packages/notifications, packages/storage]
    repository_class: AppNotificationRepositoryInterface
    overlay_class: NotificationOverlayBloc
    notifier: AppNotifier.show
  raw_exception:
    exempt: [packages/test_support, packages/fuzz_support]
  narrow_entry:
    barrels: [package:core/core.dart, package:design/design.dart]
  io_conditional:
    native_only: [test_support]
  analysis_include:
    exempt: [tool/self]
''';

final HostConfig kFixtureHost = HostConfig.parse(kFixtureHostYaml);

LintConfig get fixtureLint => kFixtureHost.lint;
