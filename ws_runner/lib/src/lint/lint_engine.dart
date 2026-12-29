import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:ws_runner/src/host/host_config.dart';
import 'package:ws_runner/src/io/io_host_files.dart';
import 'package:ws_runner/src/lint/agents_ponytail_exists_rule.dart';
import 'package:ws_runner/src/lint/agents_symbols_rule.dart';
import 'package:ws_runner/src/lint/analysis_include_rule.dart';
import 'package:ws_runner/src/lint/analytics_name_rule.dart';
import 'package:ws_runner/src/lint/arb_bn_script_rule.dart';
import 'package:ws_runner/src/lint/arb_descriptions_rule.dart';
import 'package:ws_runner/src/lint/arb_parity_rule.dart';
import 'package:ws_runner/src/lint/arb_unused_rule.dart';
import 'package:ws_runner/src/lint/bloc_barrel_import_rule.dart';
import 'package:ws_runner/src/lint/bloc_handlers_rule.dart';
import 'package:ws_runner/src/lint/bloc_layout_rule.dart';
import 'package:ws_runner/src/lint/boundary_test_imports_rule.dart';
import 'package:ws_runner/src/lint/boundary_test_real_rule.dart';
import 'package:ws_runner/src/lint/called_zero_rule.dart';
import 'package:ws_runner/src/lint/caret_constraint_rule.dart';
import 'package:ws_runner/src/lint/catch_is_rethrow_rule.dart';
import 'package:ws_runner/src/lint/clock_rule.dart';
import 'package:ws_runner/src/lint/comments_rule.dart';
import 'package:ws_runner/src/lint/const_alias_rule.dart';
import 'package:ws_runner/src/lint/directive_cache.dart';
import 'package:ws_runner/src/lint/domain_pure_rule.dart';
import 'package:ws_runner/src/lint/duplicate_test_double_rule.dart';
import 'package:ws_runner/src/lint/duplicate_test_rule.dart';
import 'package:ws_runner/src/lint/emit_after_await_rule.dart';
import 'package:ws_runner/src/lint/end_of_test_teardown_rule.dart';
import 'package:ws_runner/src/lint/enum_suffix_rule.dart';
import 'package:ws_runner/src/lint/enum_switch_wildcard_rule.dart';
import 'package:ws_runner/src/lint/expression_cast_rule.dart';
import 'package:ws_runner/src/lint/fallback_coverage_rule.dart';
import 'package:ws_runner/src/lint/fallback_values_rule.dart';
import 'package:ws_runner/src/lint/feature_anatomy_rule.dart';
import 'package:ws_runner/src/lint/file_class_match_rule.dart';
import 'package:ws_runner/src/lint/file_length_rule.dart';
import 'package:ws_runner/src/lint/finder_denylist_rule.dart';
import 'package:ws_runner/src/lint/freezed_models_rule.dart';
import 'package:ws_runner/src/lint/function_length_rule.dart';
import 'package:ws_runner/src/lint/gate_pattern_exception_rule.dart';
import 'package:ws_runner/src/lint/golden_config_rule.dart';
import 'package:ws_runner/src/lint/hard_coded_color_rule.dart';
import 'package:ws_runner/src/lint/hard_coded_layout_rule.dart';
import 'package:ws_runner/src/lint/hard_coded_type_rule.dart';
import 'package:ws_runner/src/lint/identity_expected_rule.dart';
import 'package:ws_runner/src/lint/ignore_allowlist_rule.dart';
import 'package:ws_runner/src/lint/intent_action_pair_rule.dart';
import 'package:ws_runner/src/lint/io_conditional_rule.dart';
import 'package:ws_runner/src/lint/l10n_delegates_rule.dart';
import 'package:ws_runner/src/lint/left_to_null_rule.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/literal_ui_string_rule.dart';
import 'package:ws_runner/src/lint/narrow_entry_rule.dart';
import 'package:ws_runner/src/lint/no_nosuchmethod_rule.dart';
import 'package:ws_runner/src/lint/notification_bypass_rule.dart';
import 'package:ws_runner/src/lint/one_public_type_rule.dart';
import 'package:ws_runner/src/lint/page_structure_rule.dart';
import 'package:ws_runner/src/lint/page_view_suffix_rule.dart';
import 'package:ws_runner/src/lint/ponytail_known_gaps_rule.dart';
import 'package:ws_runner/src/lint/private_doc_link_rule.dart';
import 'package:ws_runner/src/lint/pump_and_settle_rule.dart';
import 'package:ws_runner/src/lint/pure_entry_rule.dart';
import 'package:ws_runner/src/lint/random_bound_rule.dart';
import 'package:ws_runner/src/lint/raw_exception_rule.dart';
import 'package:ws_runner/src/lint/repository_either_rule.dart';
import 'package:ws_runner/src/lint/repository_interface_suffix_rule.dart';
import 'package:ws_runner/src/lint/shadowed_stub_rule.dart';
import 'package:ws_runner/src/lint/spacing_token_rule.dart';
import 'package:ws_runner/src/lint/stale_codegen_rule.dart';
import 'package:ws_runner/src/lint/stray_gitkeep_rule.dart';
import 'package:ws_runner/src/lint/stream_handle_error_rule.dart';
import 'package:ws_runner/src/lint/test_constants_rule.dart';
import 'package:ws_runner/src/lint/test_mirror_rule.dart';
import 'package:ws_runner/src/lint/test_name_rule.dart';
import 'package:ws_runner/src/lint/test_src_imports_rule.dart';
import 'package:ws_runner/src/lint/ui_config_local_rule.dart';
import 'package:ws_runner/src/lint/ui_config_shared_rule.dart';
import 'package:ws_runner/src/lint/unordered_matchers_rule.dart';
import 'package:ws_runner/src/lint/unreported_failure_rule.dart';
import 'package:ws_runner/src/lint/unused_dependency_rule.dart';
import 'package:ws_runner/src/lint/usecase_depth_rule.dart';
import 'package:ws_runner/src/lint/usecase_shape_rule.dart';
import 'package:ws_runner/src/lint/vacuous_asserts_rule.dart';
import 'package:ws_runner/src/lint/verify_once_rule.dart';
import 'package:ws_runner/src/lint/wall_clock_wait_rule.dart';
import 'package:ws_runner/src/lint/widget_test_real_bloc_rule.dart';
import 'package:ws_runner/src/workspace/host_files.dart';

/// The rule a broken `// lint-allow:` comment breaks.
const String lintAllowId = 'smriti/lint-allow';
const String lintAllowGuide = 'docs/guides/code_style.md#Custom lint rules';

/// Every custom rule, fresh: a [LintRule.crossFile] rule keeps state between
/// [LintRule.prepare] and [LintRule.check].
List<LintRule> defaultLintRules({
  DirectiveCache? directiveCache,
  HostConfig config = HostConfig.empty,
  HostFiles files = const IoHostFiles(),
}) =>
    <LintRule>[
      ..._hostRules(directiveCache, config, files),
      for (final LintRule Function() create in _plainRules) create(),
    ]..sort(
      (LintRule a, LintRule b) =>
          '${a.runtimeType}'.compareTo('${b.runtimeType}'),
    );

List<LintRule> _hostRules(
  DirectiveCache? directiveCache,
  HostConfig config,
  HostFiles files,
) {
  final LintConfig lint = config.lint;
  final UiConfigSettings? ui = lint.uiConfig;
  final File? uiFile = ui == null ? null : files.file(config.resolve(ui.file));
  return <LintRule>[
    AgentsSymbolsRule(files: files),
    AnalysisIncludeRule(exempt: lint.analysisIncludeExempt),
    DuplicateTestDoubleRule(testSupport: lint.testSupport),
    FeatureAnatomyRule(config: lint.featureAnatomy),
    IoConditionalRule(nativeOnly: lint.ioNativeOnly),
    L10nDelegatesRule(appFile: lint.l10nAppFile),
    NarrowEntryRule(barrels: lint.narrowEntryBarrels),
    NotificationBypassRule(config: lint.notificationBypass),
    PureEntryRule(cache: directiveCache, config: lint.pureEntry),
    RawExceptionRule(exempt: lint.rawExceptionExempt),
    SpacingTokenRule(
      uiConfigSource: uiFile != null && uiFile.existsSync()
          ? uiFile.readAsStringSync()
          : null,
      className: ui?.className ?? 'the UI config',
    ),
    StaleCodegenRule(files: files),
    UiConfigLocalRule(config: ui),
    UiConfigSharedRule(config: ui),
    UnusedDependencyRule(toolOnly: lint.toolOnlyDependencies),
  ];
}

final List<LintRule Function()> _plainRules = <LintRule Function()>[
  AgentsPonytailExistsRule.new,
  AnalyticsNameRule.new,
  ArbBnScriptRule.new,
  ArbDescriptionsRule.new,
  ArbParityRule.new,
  ArbUnusedRule.new,
  BlocBarrelImportRule.new,
  BlocHandlersRule.new,
  BlocLayoutRule.new,
  BoundaryTestImportsRule.new,
  BoundaryTestRealRule.new,
  CalledZeroRule.new,
  CaretConstraintRule.new,
  CatchIsRethrowRule.new,
  ClockRule.new,
  CommentsRule.new,
  ConstAliasRule.new,
  DomainPureRule.new,
  DuplicateTestRule.new,
  EmitAfterAwaitRule.new,
  EndOfTestTeardownRule.new,
  EnumSuffixRule.new,
  EnumSwitchWildcardRule.new,
  ExpressionCastRule.new,
  FallbackCoverageRule.new,
  FallbackValuesRule.new,
  FileClassMatchRule.new,
  FileLengthRule.new,
  FinderDenylistRule.new,
  FreezedModelsRule.new,
  FunctionLengthRule.new,
  GatePatternExceptionRule.new,
  GoldenConfigRule.new,
  HardCodedColorRule.new,
  HardCodedLayoutRule.new,
  HardCodedTypeRule.new,
  IdentityExpectedRule.new,
  IgnoreAllowlistRule.new,
  IntentActionPairRule.new,
  LeftToNullRule.new,
  LiteralUiStringRule.new,
  NoNoSuchMethodRule.new,
  OnePublicTypeRule.new,
  PageStructureRule.new,
  PageViewSuffixRule.new,
  PonytailKnownGapsRule.new,
  PrivateDocLinkRule.new,
  PumpAndSettleRule.new,
  RandomBoundRule.new,
  RepositoryEitherRule.new,
  RepositoryInterfaceSuffixRule.new,
  ShadowedStubRule.new,
  StrayGitkeepRule.new,
  StreamHandleErrorRule.new,
  TestConstantsRule.new,
  TestMirrorRule.new,
  TestNameRule.new,
  TestSrcImportsRule.new,
  UnorderedMatchersRule.new,
  UnreportedFailureRule.new,
  UsecaseDepthRule.new,
  UsecaseShapeRule.new,
  VacuousAssertsRule.new,
  VerifyOnceRule.new,
  WallClockWaitRule.new,
  WidgetTestRealBlocRule.new,
];

final RegExp _allowLine = RegExp(r'^\s*//\s*lint-allow\b(.*)$');
final RegExp _separator = RegExp(r'^(—|–|--|-)\s*');
final RegExp _whitespace = RegExp(r'\s');
final RegExp _workflowCitation = RegExp(
  r"\b(?:plans?|plan's|step's|chains?|briefs?|specs?)\b"
  r'|\b(?:the|this) step\b(?!\s+failure)',
  caseSensitive: false,
);

/// Runs [rules] and applies `// lint-allow: smriti/<rule> — <reason>`: on the
/// line above a violation it silences that rule for that line. An unknown id,
/// a missing reason or an allow that silences nothing is a [lintAllowId]
/// violation, which cannot itself be silenced.
class LintEngine {
  LintEngine(this.rules);

  final List<LintRule> rules;

  late final Set<String> _known = <String>{
    for (final LintRule r in rules) r.id,
  };

  /// Every id a run can report, [lintAllowId] last.
  List<String> get ids => <String>[
    for (final LintRule r in rules) r.id,
    lintAllowId,
  ];

  /// The violations in [targets] (root-relative path → source), sorted by
  /// path and line. A [LintRule.crossFile] rule is prepared with [workspace]
  /// (read only if such a rule applies to a target) overlaid by [targets].
  /// Awaits [LintRule.resolve] of each [LintRule.crossFile] rule that applies
  /// to a target, over [workspace] overlaid by [targets]; call before [run]
  /// with the same arguments.
  Future<void> resolve(
    String root,
    Map<String, String> targets, {
    Map<String, String> Function()? workspace,
  }) async {
    final Set<LintRule> active = <LintRule>{
      for (final MapEntry<String, String>(
            key: String path,
            value: String source,
          )
          in targets.entries)
        for (final LintRule r in rules)
          if (r.crossFile &&
              r.appliesTo(path) &&
              r.reportsOn(path) &&
              r.mayReport(path, source))
            r,
    };
    if (active.isEmpty) {
      return;
    }
    final Map<String, String> pool = <String, String>{
      ...?workspace?.call(),
      ...targets,
    };
    for (final LintRule r in rules) {
      if (active.contains(r)) {
        await r.resolve(root, targets.keys.toSet(), pool);
      }
    }
  }

  List<LintViolation> run(
    Map<String, String> targets, {
    Map<String, String> Function()? workspace,
  }) {
    final Map<String, List<LintRule>> checked = _applicableRules(targets);
    final Set<LintRule> active = <LintRule>{
      for (final List<LintRule> list in checked.values) ...list,
    };
    _prepareAll(active, targets, workspace);

    final List<LintViolation> out = <LintViolation>[];
    for (final MapEntry<String, String>(key: String path, value: String source)
        in targets.entries) {
      final List<LintViolation> found = _checkFile(
        path,
        source,
        checked[path]!,
      );
      out.addAll(_suppress(path, source, found));
    }
    return out..sort(_compareViolations);
  }

  Map<String, List<LintRule>> _applicableRules(
    Map<String, String> targets,
  ) => <String, List<LintRule>>{
    for (final MapEntry<String, String>(key: String path, value: String source)
        in targets.entries)
      path: <LintRule>[
        for (final LintRule r in rules)
          if (r.appliesTo(path) &&
              r.reportsOn(path) &&
              r.mayReport(path, source))
            r,
      ],
  };

  void _prepareAll(
    Set<LintRule> active,
    Map<String, String> targets,
    Map<String, String> Function()? workspace,
  ) {
    Map<String, String>? all;
    for (final LintRule r in rules) {
      if (!active.contains(r)) {
        continue;
      }
      final Map<String, String> pool;
      if (r.crossFile && workspace != null) {
        pool = all ??= <String, String>{...workspace(), ...targets};
      } else {
        pool = targets;
      }
      r.prepare(<String, String>{
        for (final MapEntry<String, String> e in pool.entries)
          if (r.appliesTo(e.key)) e.key: e.value,
      });
    }
  }

  List<LintViolation> _checkFile(
    String path,
    String source,
    List<LintRule> applicable,
  ) {
    final CompilationUnit? unit = applicable.any((LintRule r) => r.needsUnit)
        ? parseString(
            content: source,
            path: path,
            throwIfDiagnostics: false,
          ).unit
        : null;
    return <LintViolation>[
      for (final LintRule r in applicable) ...r.check(path, source, unit),
    ];
  }

  List<LintViolation> _suppress(
    String path,
    String source,
    List<LintViolation> found,
  ) {
    if (!source.contains('lint-allow')) {
      return found;
    }
    final List<LintViolation> kept = <LintViolation>[...found];
    final List<LintViolation> problems = <LintViolation>[];
    final List<String> lines = source.split('\n');
    for (int i = 0; i < lines.length; i++) {
      if (!lines[i].contains('lint-allow')) {
        continue;
      }
      final RegExpMatch? m = _allowLine.firstMatch(lines[i]);
      if (m == null) {
        continue;
      }
      final int line = i + 1;
      final String? message = _applyAllow(m.group(1)!, line, kept);
      if (message != null) {
        problems.add(_allowProblem(path, line, message));
      }
    }
    return <LintViolation>[...kept, ...problems];
  }

  String? _applyAllow(String rest, int line, List<LintViolation> kept) {
    if (!rest.startsWith(':')) {
      return 'write `// lint-allow: smriti/<rule> — <reason>`';
    }
    final _Allow allow = _parseAllow(rest.substring(1).trim());
    final String? issue = _allowIssue(allow);
    if (issue != null) {
      return issue;
    }
    final int before = kept.length;
    kept.removeWhere(
      (LintViolation v) => v.rule == allow.rule && v.line == line + 1,
    );
    if (kept.length == before) {
      return 'silences nothing: no ${allow.rule} violation on line ${line + 1}';
    }
    return null;
  }

  String? _allowIssue(_Allow allow) {
    final String rule = allow.rule;
    if (rule == lintAllowId) {
      return '$lintAllowId cannot be silenced';
    }
    if (!_known.contains(rule)) {
      final List<String> known = _known.toList()..sort();
      return 'unknown rule `$rule`; known: ${known.join(', ')}';
    }
    if (allow.reason.isEmpty) {
      return 'needs a reason: `// lint-allow: $rule — <reason>`';
    }
    if (_workflowCitation.hasMatch(allow.reason)) {
      return "a lint-allow reason names the code's real limitation, not the plan or step that produced it";
    }
    return null;
  }
}

class _Allow {
  const _Allow(this.rule, this.reason);

  final String rule;
  final String reason;
}

_Allow _parseAllow(String body) {
  final int space = body.indexOf(_whitespace);
  if (space < 0) {
    return _Allow(body, '');
  }
  return _Allow(
    body.substring(0, space),
    body.substring(space).trim().replaceFirst(_separator, '').trim(),
  );
}

LintViolation _allowProblem(String path, int line, String message) =>
    LintViolation(
      rule: lintAllowId,
      path: path,
      line: line,
      message: message,
      guide: lintAllowGuide,
    );

int _compareViolations(LintViolation a, LintViolation b) {
  if (a.path != b.path) {
    return a.path.compareTo(b.path);
  }
  if (a.line != b.line) {
    return a.line.compareTo(b.line);
  }
  return a.rule.compareTo(b.rule);
}
