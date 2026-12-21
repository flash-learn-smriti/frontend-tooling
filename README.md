# frontend-tooling

Developer tooling for the Smriti Flutter frontend, kept in its own repository so the tools and
the app are maintained separately. A standalone Dart pub workspace.

## Layout

| Path | What |
| --- | --- |
| `agentctl/` | the agent workflow CLI (`dart run agentctl/bin/agentctl.dart`) |
| `ws_runner/` | workspace runner: parallel test/lint across a host's packages (`ws_runner/ws.sh`) |
| `claude-marketplace/` | Claude Code marketplace `smriti`: plugins `agentctl` (plan skills, plan-critic agent) and `dart-lsp` |
| `scripts/` | one-off mock-migration helpers |
| `docs/` | the workflow docs, see `docs/README.md` |

## How the frontend consumes it

In `smriti-mono` this repo is the `tooling/` submodule, next to `frontend/`; the frontend finds it
at `../tooling`, or at `TOOLING_DIR` when set. CI clones this repo's `main`. The frontend calls
`<tooling>/ws_runner/ws.sh` and `dart run <tooling>/agentctl/bin/agentctl.dart` through its `just`
recipes, and registers the marketplace from `../tooling/claude-marketplace`.

## Develop

```bash
just deps      # dart pub get
just lint      # analyze --fatal-infos plus a format check
just test      # ws_runner then agentctl; PKG=agentctl just test for one (agentctl's suite is slow)
just format
just codegen   # build_runner in agentctl
```

Tests are self-contained: none needs the frontend checked out.
