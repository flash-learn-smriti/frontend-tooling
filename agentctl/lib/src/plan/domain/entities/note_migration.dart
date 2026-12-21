import 'package:freezed_annotation/freezed_annotation.dart';

part 'note_migration.freezed.dart';

@freezed
abstract class NoteMigration with _$NoteMigration {
  const factory NoteMigration({
    required Map<String, String> writes,
    required List<String> conflicts,
  }) = _NoteMigration;
}
