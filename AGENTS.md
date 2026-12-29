# AGENTS.md

Standalone Dart pub workspace holding the frontend's tooling: `agentctl/`, `ws_runner/`,
`claude-marketplace/`, `scripts/`, `docs/`. See `README.md` for the layout.

## Rules

1. No prose comments in Dart. Only `ponytail:` limitations, directives (`ignore`, `quality-ignore`, ...) and `///`
   on exported API survive; rename or extract instead. Don't remove a `ponytail:` in passing.
2. Generated code is committed; run `just codegen` after changing annotations.
3. Bump the package's `pubspec.yaml` version with every change to it.
4. Tests are self-contained: no host (frontend) checkout, no network; build fixtures in a temp dir.
5. Host specifics (paths, package lists, recipes) belong to the host's config, not to this repo.
6. `just lint` and `just test` pass before you call it done.

## Packages

- `agentctl/AGENTS.md`
- `ws_runner/AGENTS.md`

## Environment

- `WS_ROOT` (optional): host-doc checks run when it points at a host checkout, and skip otherwise.
