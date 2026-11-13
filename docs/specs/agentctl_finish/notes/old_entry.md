---
tags:
  - spec-note
topic: agentctl_finish
kind: entity
---
# OldEntry

One parsed acceptance bullet or decision row ([[specs/agentctl_finish/notes/old_forms|old forms]]).

Where it lives: `tool/agentctl/lib/src/plan/domain/entities/old_entry.dart`, freezed.

```dart
@freezed
abstract class OldEntry with _$OldEntry {
  const factory OldEntry({
    required String id,    // 'A3' or 'D3'
    String? topic,         // a row's raw Topic cell; null for a bullet
    required String text,  // the bullet's or the Decision cell's text, lines joined by '\n'
    required int start,    // index of its first line in the file split on '\n'
    required int end,      // index after its last line (continuation lines included)
  }) = _OldEntry;
}
```

## Decisions

D7.
