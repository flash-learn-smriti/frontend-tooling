set shell := ["zsh", "-c"]
set windows-shell := ["pwsh", "-NoLogo", "-NoProfile", "-Command"]

PKG := ""

NAME     := env_var_or_default("NAME", "")
ISSUE    := env_var_or_default("ISSUE", "")
TOPIC    := env_var_or_default("TOPIC", "")
N        := env_var_or_default("N", "")
STEP     := env_var_or_default("STEP", "")
YES      := env_var_or_default("YES", "")
FORCE    := env_var_or_default("FORCE", "")
RETRY    := env_var_or_default("RETRY", "")
OVERRIDE := env_var_or_default("OVERRIDE", "")
REASON   := env_var_or_default("REASON", "")
AGENTCTL := "dart run agentctl/bin/agentctl.dart"
TRUSTED  := if os_family() == "windows" { "& ./agentctl/bin/agentctl_trusted.ps1" } else { "zsh agentctl/bin/agentctl_trusted.sh" }
SLUG     := env_var_or_default("SLUG", "")

MAIN_CHECKOUT       := "../tooling"
FEATURE_START_FLAGS := "--self-hosting"

import "scripts/just/workflow.just"

default:
    @just --list

deps:
    dart pub get

analyze:
    cd agentctl && dart analyze --fatal-infos
    cd ws_runner && dart analyze --fatal-infos

[unix]
test:
    #!/usr/bin/env zsh
    set -euo pipefail
    if [ -n "{{PKG}}" ]; then
        cd "{{PKG}}" && dart test
    else
        (cd ws_runner && dart test)
        (cd agentctl && dart test)
    fi

[windows]
[script("pwsh", "-NoLogo", "-NoProfile")]
test:
    $ErrorActionPreference = 'Stop'
    $PSNativeCommandUseErrorActionPreference = $true
    if ('{{PKG}}') {
        Set-Location '{{PKG}}'; dart test
    } else {
        Push-Location ws_runner; dart test; Pop-Location
        Push-Location agentctl; dart test; Pop-Location
    }

format:
    dart format agentctl ws_runner

[unix]
quality:
    #!/usr/bin/env zsh
    set -euo pipefail
    ws_runner/ws.sh --root . quality --fatal-warnings

[windows]
[script("pwsh", "-NoLogo", "-NoProfile")]
quality:
    $ErrorActionPreference = 'Stop'
    $PSNativeCommandUseErrorActionPreference = $true
    ws_runner/ws.ps1 --root . quality --fatal-warnings

lint: lint-code quality

lint-code: analyze
    dart format --set-exit-if-changed --output=none agentctl ws_runner

codegen:
    cd agentctl && dart run build_runner build --delete-conflicting-outputs

# vault links, note names, folders, frontmatter
[unix]
docs-check:
    #!/usr/bin/env zsh
    set -euo pipefail
    {{AGENTCTL}} docs-check | jq -r '.summary, (.issues // [] | .[])'
