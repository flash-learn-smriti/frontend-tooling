---
tags:
  - spec-note
topic: agentctl_integration_test
kind: decision
id: D8
---
# D8 · Setup, doctor and preflight own the warm state

Setup installs Xvfb and Mesa (GTK 3, libsecret, clang, cmake, ninja and pkg-config are already installed) and runs `flutter precache --linux`; doctor checks all of them and the `linux-x64` engine artifacts. Preflight of a chain with a device step seeds native assets and stops with a `GateError`, as `requireTools` does, when Xvfb or the artifacts are missing. The sqlite3 hook's download already lives in the seeded `.dart_tool/hooks_runner/shared/`. (user)
