---
tags:
  - spec-note
topic: agentctl_dep
kind: behaviour
id: A6
---
# A6 · Given pub add fails

Given `pub add` fails, when the deps phase runs, then the pubspec and `pubspec.lock`
are put back as they were and the run halts at `01-01 deps` with the last 15 lines of pub's
output; an output that looks like an outage is retried first, as `pub get` is;
`OVERRIDE=01-01/deps` is refused.
