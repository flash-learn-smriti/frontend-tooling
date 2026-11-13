import 'package:freezed_annotation/freezed_annotation.dart';

part 'finding.freezed.dart';

/// A review finding that survived (or didn't) its skeptic.
@Freezed(fromJson: false, toJson: false)
abstract class Finding with _$Finding {
  const factory Finding({
    required String id,
    required Map<String, Object?> data,
    @Default(false) bool refuted,
    @Default('') String skeptic,

    /// Whether its skeptic has run; the state is saved after every agent, so a
    /// halt mid-review loses nothing already paid for.
    @Default(false) bool challenged,

    /// The reviewer run it came from: the step id (spec) or `B1`… (quality). A
    /// finding saved without one is challenged alone.
    @Default('') String source,

    /// The fixer could not fix it by the review's last rung: it stays on the PR
    /// for the human reviewer, with [deferReason].
    @Default(false) bool deferred,
    @Default('') String deferReason,

    /// Whether the "not fixed" reply is on the PR.
    @Default(false) bool replied,
  }) = _Finding;

  const Finding._();

  factory Finding.fromJson(Map<String, Object?> j) => Finding(
    id: '${j['id']}',
    data: (j['data']! as Map).cast<String, Object?>(),
    refuted: j['refuted'] == true,
    skeptic: '${j['skeptic'] ?? ''}',
    challenged: j['challenged'] != false,
    source: '${j['source'] ?? ''}',
    deferred: j['deferred'] == true,
    deferReason: '${j['defer_reason'] ?? ''}',
    replied: j['replied'] == true,
  );

  String get title => '${data['title']}';
  String get file => '${data['file']}';
  int get line => (data['line'] as num?)?.toInt() ?? 1;
  String get category => '${data['category']}';
  String get package => '${data['package'] ?? ''}';
  bool get isCorrectness => category == 'correctness' || category == 'spec';

  /// A defect in a test (a vacuous property, a weak generator): no new test
  /// can fail on it.
  bool get inTest => file.contains('/test/') || file.startsWith('test/');

  /// A hand-written `lib/` file: its fix must come with a test.
  bool get inLib => file.contains('/lib/') || file.startsWith('lib/');

  /// The test names and file paths whose deletion or renaming is the fix.
  List<String> get removeTests => [
    for (final t in (data['remove_tests'] as List?) ?? const [])
      if ('$t'.trim().isNotEmpty) '$t'.trim(),
  ];

  Map<String, Object?> toJson() => {
    'id': id,
    'data': data,
    'refuted': refuted,
    'skeptic': skeptic,
    'challenged': challenged,
    'source': source,
    'deferred': deferred,
    'defer_reason': deferReason,
    'replied': replied,
  };
}
