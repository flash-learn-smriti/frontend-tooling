import 'package:freezed_annotation/freezed_annotation.dart';

part 'gate_call.freezed.dart';

// quality-ignore: cyclomatic-complexity — toArgs is one exhaustive switch that maps each call variant to its CLI words.

@Freezed(fromJson: false, toJson: false)
sealed class GateCall with _$GateCall {
  const GateCall._();

  const factory GateCall.red(
    String topic,
    String step, {
    @Default(false) bool fix,
  }) = RedCall;

  const factory GateCall.green(String topic, String step, {String? config}) =
      GreenCall;

  const factory GateCall.snap(String topic, String step) = SnapCall;

  const factory GateCall.polish(
    String topic,
    String step, {
    @Default(false) bool verify,
    @Default(false) bool thenVerify,
  }) = PolishCall;

  const factory GateCall.check(String topic, String step, {String? config}) =
      CheckCall;

  const factory GateCall.chainGate(
    String topic,
    String tag, {
    required String base,
  }) = ChainGateCall;

  const factory GateCall.chainLint(
    String topic,
    String tag, {
    required String base,
  }) = ChainLintCall;

  const factory GateCall.chainTests(
    String topic,
    String tag, {
    required String base,
  }) = ChainTestsCall;

  const factory GateCall.platformBuilds(String topic, String tag) =
      PlatformBuildsCall;

  const factory GateCall.routeWalk(String topic, String tag) = RouteWalkCall;

  const factory GateCall.bench(String topic) = BenchCall;

  const factory GateCall.quick(
    String topic, {
    required String since,
    String? requireNewTest,
    String? allowRemoved,
  }) = QuickCall;

  const factory GateCall.tests(List<String> files) = TestsCall;

  List<String> toArgs() => switch (this) {
    RedCall(:final String topic, :final String step, :final bool fix) =>
      <String>['red', topic, step, if (fix) '--fix'],
    GreenCall(:final String topic, :final String step, :final String? config) =>
      <String>['green', topic, step, if (config != null) '--config=$config'],
    SnapCall(:final String topic, :final String step) => <String>[
      'snap',
      topic,
      step,
    ],
    PolishCall(
      :final String topic,
      :final String step,
      :final bool verify,
      :final bool thenVerify,
    ) =>
      <String>[
        'polish',
        topic,
        step,
        if (verify) '--verify',
        if (thenVerify) '--then-verify',
      ],
    CheckCall(:final String topic, :final String step, :final String? config) =>
      <String>['check', topic, step, if (config != null) '--config=$config'],
    ChainGateCall(:final String topic, :final String tag, :final String base) =>
      <String>['chain-gate', topic, tag, '--base=$base'],
    ChainLintCall(:final String topic, :final String tag, :final String base) =>
      <String>['chain-lint', topic, tag, '--base=$base'],
    ChainTestsCall(
      :final String topic,
      :final String tag,
      :final String base,
    ) =>
      <String>['chain-tests', topic, tag, '--base=$base'],
    PlatformBuildsCall(:final String topic, :final String tag) => <String>[
      'platform-builds',
      topic,
      tag,
    ],
    RouteWalkCall(:final String topic, :final String tag) => <String>[
      'route-walk',
      topic,
      tag,
    ],
    BenchCall(:final String topic) => <String>['bench', topic],
    QuickCall(
      :final String topic,
      :final String since,
      :final String? requireNewTest,
      :final String? allowRemoved,
    ) =>
      <String>[
        'quick',
        topic,
        '--since=$since',
        if (requireNewTest != null) '--require-new-test=$requireNewTest',
        if (allowRemoved != null) '--allow-removed=$allowRemoved',
      ],
    TestsCall(:final List<String> files) => <String>['t', ...files],
  };
}
