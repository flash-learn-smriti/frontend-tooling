---
tags:
  - spec-note
topic: agentctl_integration_test
kind: behaviour
id: A19
---
# A19 · Setup installs and doctor checks the Linux device toolchain

Given a machine without Xvfb, when `mise run doctor` runs, then it reports `Xvfb` missing with the install hint; it likewise reports a missing Mesa, GTK 3, libsecret, clang, cmake, ninja or pkg-config, and missing `linux-x64` engine artifacts. When `mise run setup:system` and then `mise run setup` run on Arch, Debian/Ubuntu or Fedora, then the first installs them and the second runs `flutter precache --linux`, after which doctor reports none missing.

## Decisions

[[specs/agentctl_integration_test/notes/d8_warm_state|D8]]
