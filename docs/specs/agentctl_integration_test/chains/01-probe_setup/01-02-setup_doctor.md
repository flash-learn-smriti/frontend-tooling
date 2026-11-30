---
id: 01-02
title: Setup installs, and doctor checks, the Linux device toolchain
packages: [.]
tdd: none
runner: human
decisions: [D8]
read: []
files:
  - tool/setup/system_packages.sh
  - tool/setup/doctor.sh
  - mise.toml
verify:
  - bash -n tool/setup/system_packages.sh tool/setup/doctor.sh
  - mise run doctor
commit: "build(setup): Xvfb, Mesa and the Linux engine artifacts"
---
# 01-02 · Setup and doctor

Part of [[specs/agentctl_integration_test/plan|plan]] · a [[specs/agentctl_integration_test/notes/human_chain|human chain]] step.

## Goal

A machine set up with `mise run setup` can run device tests offline, and `mise run doctor` names whatever is missing
([[specs/agentctl_integration_test/notes/a19_doctor|A19]]).

## Do

- `tool/setup/system_packages.sh`: add Xvfb and Mesa per distro — Arch `xorg-server-xvfb mesa`, Debian/Ubuntu
  `xvfb libgl1-mesa-dri`, Fedora `xorg-x11-server-Xvfb mesa-dri-drivers` (plus whatever P1–P2 found missing).
- `mise.toml`: the `setup` task runs `flutter precache --linux` after `just deps`.
- `tool/setup/doctor.sh`: check `Xvfb`, `clang`, `cmake`, `ninja` and `pkg-config` on `PATH`;
  `pkg-config --exists gtk+-3.0 libsecret-1`; Mesa's software GL driver (`swrast_dri.so` or `libgallium*.so` under `/usr/lib*/dri/` or `/usr/lib/*/dri/`); and `<flutter root>/bin/cache/artifacts/engine/linux-x64`.
  Each miss prints its fix (`mise run setup:system` or `flutter precache --linux`), as the existing checks do.
- Run `mise run setup:system` and `mise run setup` here, then `mise run doctor` until it is clean.

## Don't

- Don't make doctor start Xvfb or build the app; presence checks only.
- Don't touch `tool/agentctl`; preflight's checks are 05-03.
