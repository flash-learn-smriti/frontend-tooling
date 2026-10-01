---
tags:
  - spec-note
topic: orchestrator_v3
kind: entity
---
# VariantContent

`packages/flash_card/lib/src/database/variant_content.dart`, freezed sealed class, exported from the flash_card barrel.

- Constructors: `.shortAnswer({required String prompt, required String answer})`, `.fillBlank({required String prompt})`, `.trueFalse({required String prompt, required bool answer})`, `.mcq({required String prompt, required List<String> choices, required int answer})`.
- `VariantType get type`; `Map<String, dynamic> toJson()` with keys `prompt`, `answer`, `choices`.
- `factory VariantContent.fromRow(VariantType type, Map<String, dynamic> json)` never throws: missing or mistyped keys fall back to `''`, `false`, `0`, `const []`; MCQ choices are `.toString()`-ed.
- `static final RegExp blankPattern = RegExp(r'\{\{(.*?)\}\}', dotAll: true)` for fill-blank prompts.
- Stored per variant by `CardDao` as `VariantRow = ({String? id, VariantContent content, List<String> tags})`.
