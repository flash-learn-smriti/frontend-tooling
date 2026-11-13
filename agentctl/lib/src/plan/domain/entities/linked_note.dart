import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

part 'linked_note.freezed.dart';

final _frontmatter = RegExp(r'^---\r?\n(.*?)\r?\n---\r?\n?', dotAll: true);

/// One parsed `docs/specs/<topic>/notes/<name>.md`: its path and name, the
/// frontmatter values `plan-check` judges, and the body every brief inlines.
@freezed
abstract class LinkedNote with _$LinkedNote {
  const factory LinkedNote({
    required String path,
    required String name,
    required String body,
    String? topic,
    String? kind,
    String? id,
    @Default(false) bool specNote,
  }) = _LinkedNote;

  /// The note at [path]: its frontmatter values and its body.
  static LinkedNote parse(String path, String source) {
    final match = _frontmatter.firstMatch(source);
    Object? yaml;
    try {
      yaml = match == null ? null : loadYaml(match.group(1)!);
    } on YamlException {
      yaml = null;
    }
    final map = yaml is YamlMap ? yaml : null;
    String? text(String key) {
      final value = map?[key];
      return value is String ? value : null;
    }

    final tags = map?['tags'];
    return LinkedNote(
      path: path,
      name: p.posix.basenameWithoutExtension(path),
      body: source.replaceFirst(_frontmatter, '').trim(),
      topic: text('topic'),
      kind: text('kind'),
      id: text('id'),
      specNote: tags is YamlList && tags.contains('spec-note'),
    );
  }
}
