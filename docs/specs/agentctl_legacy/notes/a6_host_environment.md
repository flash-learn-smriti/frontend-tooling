---
tags:
  - spec-note
topic: agentctl_legacy
kind: behaviour
id: A6
---
# A6 · the host environment

Given the real process, when `IoHostEnvironment` is asked, then `['PATH']` equals
`Platform.environment['PATH']`, a key no process sets (`AGENTCTL_LEGACY_UNSET_KEY`) is `null`, and
`all` equals `Platform.environment`.

Given `MapHostEnvironment({'A': '1'})`, then `['A']` is `'1'`, `['B']` is `null` and `all` is
`{'A': '1'}`. Given a container after `configureDependencies(GetIt.asNewInstance())`, then
`HostEnvironment` resolves to an `IoHostEnvironment`.

## Decisions

D8.
