import 'package:freezed_annotation/freezed_annotation.dart';

part 'gate_call.freezed.dart';

/// One typed gate request: the argv the gate binary is run with.
@Freezed(fromJson: false, toJson: false)
sealed class GateCall with _$GateCall {
  const GateCall._();

  const factory GateCall.red(
    String topic,
    String step, {
    @Default(false) bool fix,
  }) = RedCall;

  const factory GateCall.green(String topic, String step) = GreenCall;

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

  const factory GateCall.bench(String topic) = BenchCall;

  const factory GateCall.quick(
    String topic, {
    required String since,
    String? requireNewTest,
    String? allowRemoved,
  }) = QuickCall;

  const factory GateCall.tests(List<String> files) = TestsCall;

  /// The argv the gate binary is run with; its first element names the command.
  List<String> toArgs() => switch (this) {
    RedCall(:final topic, :final step, :final fix) => [
      'red',
      topic,
      step,
      if (fix) '--fix',
    ],
    GreenCall(:final topic, :final step) => ['green', topic, step],
    SnapCall(:final topic, :final step) => ['snap', topic, step],
    PolishCall(:final topic, :final step, :final verify, :final thenVerify) => [
      'polish',
      topic,
      step,
      if (verify) '--verify',
      if (thenVerify) '--then-verify',
    ],
    CheckCall(:final topic, :final step, :final config) => [
      'check',
      topic,
      step,
      if (config != null) '--config=$config',
    ],
    ChainGateCall(:final topic, :final tag, :final base) => [
      'chain-gate',
      topic,
      tag,
      '--base=$base',
    ],
    BenchCall(:final topic) => ['bench', topic],
    QuickCall(
      :final topic,
      :final since,
      :final requireNewTest,
      :final allowRemoved,
    ) =>
      [
        'quick',
        topic,
        '--since=$since',
        if (requireNewTest != null) '--require-new-test=$requireNewTest',
        if (allowRemoved != null) '--allow-removed=$allowRemoved',
      ],
    TestsCall(:final files) => ['t', ...files],
  };
}
