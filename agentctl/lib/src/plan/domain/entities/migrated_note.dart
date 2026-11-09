import 'package:agentctl/src/plan/domain/entities/old_entry.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'migrated_note.freezed.dart';

/// The note file one [OldEntry] becomes.
@freezed
abstract class MigratedNote with _$MigratedNote {
  const factory MigratedNote({
    required OldEntry entry,
    required String name,
    required String title,
    required String content,
  }) = _MigratedNote;
}
