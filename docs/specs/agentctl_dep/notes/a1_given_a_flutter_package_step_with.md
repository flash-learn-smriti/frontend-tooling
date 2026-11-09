---
tags:
  - spec-note
topic: agentctl_dep
kind: behaviour
id: A1
---
# A1 · Given a Flutter package step with

Given a Flutter package step with `deps: {add: ["collection:^1.19.0", "dev:fuzz_support"], remove: [equatable]}`,
when the deps phase runs, then it runs `flutter pub remove equatable`, then
`flutter pub add collection:^1.19.0 dev:fuzz_support:any` in the package's directory, then
`agentctl deps`, and makes one commit with `Agent-Phase: deps` holding the pubspec and
`pubspec.lock`, before red.
