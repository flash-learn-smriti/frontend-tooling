---
id: 06-04
title: auth mappers preserve fields
goal: G12
packages: [feature_auth]
tdd: characterize
workspace_red_ok: false
decisions: [D25, D28]
read: [packages/feature_auth/lib/src/data/models/mappers/auth_mappers.dart, packages/feature_auth/test/src/data/models/mappers/auth_mappers_test.dart, packages/fuzz_support/AGENTS.md]
tests:
  - file: packages/feature_auth/test/src/data/models/mappers/auth_mappers_property_test.dart
    cases:
      - "SignInCredentials toDto keeps email and password (A40)"
      - "SignUpCredentials toDto keeps name, email and password (A40)"
      - "SignInResponseDto toEntity keeps the access token, refresh token and user id (A40)"
verify: ["cd packages/feature_auth && flutter test --no-pub test/src/data"]
forbid: []
commit: "test(auth): mapper field-preservation properties"
---
# 06-04 · Auth mappers

Part of [[specs/orchestrator_v3/plan|plan]] · goal G12 · a [[specs/orchestrator_v3/notes/characterize|characterize]] step using [[specs/orchestrator_v3/notes/fuzz_support|fuzz_support]].

## Goal

Credentials and tokens cross the data boundary unchanged, for any value.

## Do

- Bump `packages/feature_auth/pubspec.yaml` `version:` 0.3.1 → 0.3.2; add `fuzz_support: any` under `dev_dependencies`.
- Arbitrary strings from `fuzzText()` for every field (empty allowed); build `SignInCredentials`, `SignUpCredentials` and `SignInResponseDto` directly; assert each field of `toDto()` / `toEntity()` equals its source.
- Each property uses `fuzzProperty` defaults.

## Don't

- Don't change any file under `lib/`.
- Don't sanitize or normalise inputs in the test to make a property pass.
