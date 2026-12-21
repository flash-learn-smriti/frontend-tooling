set shell := ["bash", "-c"]

PKG := ""

default:
    @just --list

deps:
    dart pub get

analyze:
    cd agentctl && dart analyze --fatal-infos
    cd ws_runner && dart analyze --fatal-infos

test:
    #!/usr/bin/env bash
    set -euo pipefail
    if [ -n "{{PKG}}" ]; then
        cd "{{PKG}}" && dart test
    else
        (cd ws_runner && dart test)
        (cd agentctl && dart test)
    fi

format:
    dart format agentctl ws_runner

lint: analyze
    dart format --set-exit-if-changed --output=none agentctl ws_runner

codegen:
    cd agentctl && dart run build_runner build --delete-conflicting-outputs
