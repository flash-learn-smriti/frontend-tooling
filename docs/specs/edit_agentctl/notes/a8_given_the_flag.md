---
tags:
  - spec-note
topic: edit_agentctl
kind: behaviour
id: A8
---
# A8 · Given the flag

Given the flag, when `tool/agentctl/**` is modified, then neither the startup protected-path check nor the after-agent check fires; a modified `tool/agentctl/analysis_options.yaml`, `tool/check_import_boundaries.sh`, `justfile` or `docs/` file still fails or halts.
