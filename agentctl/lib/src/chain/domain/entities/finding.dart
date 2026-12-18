import 'package:freezed_annotation/freezed_annotation.dart';

part 'finding.freezed.dart';

@Freezed(fromJson: false, toJson: false)
abstract class Finding with _$Finding {
  const factory Finding({
    required String id,
    required Map<String, Object?> data,
    @Default(false) bool refuted,
    @Default('') String skeptic,

    @Default(false) bool challenged,

    @Default('') String source,

    @Default(false) bool deferred,
    @Default('') String deferReason,

    @Default(false) bool replied,
  }) = _Finding;

  const Finding._();

  factory Finding.fromJson(Map<String, Object?> j) => Finding(
    id: '${j['id']}',
    data: (j['data']! as Map<Object?, Object?>).cast<String, Object?>(),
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
  String get rule => '${data['rule'] ?? ''}'.trim();
  String get package => '${data['package'] ?? ''}';
  bool get isCorrectness => category == 'correctness' || category == 'spec';

  bool get inTest => file.contains('/test/') || file.startsWith('test/');

  bool get inLib => file.contains('/lib/') || file.startsWith('lib/');

  List<String> get removeTests => <String>[
    for (final Object? t
        in (data['remove_tests'] as List<Object?>?) ?? const <Object?>[])
      if ('$t'.trim().isNotEmpty) '$t'.trim(),
  ];

  Map<String, Object?> toJson() => <String, Object?>{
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
