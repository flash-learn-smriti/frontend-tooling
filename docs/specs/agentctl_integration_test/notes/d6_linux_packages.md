---
tags:
  - spec-note
topic: agentctl_integration_test
kind: decision
id: D6
---
# D6 · Integration files only in a package with a Linux runner

`tests[].file` may be `<pkg>/integration_test/**/*_test.dart` only when `<pkg>/linux/` exists (today only `apps/smriti`). A verify runs integration files only with `-d linux`, `-d` takes no other device, and a `-d linux` command names only integration files. (user)
