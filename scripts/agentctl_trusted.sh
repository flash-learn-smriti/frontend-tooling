#!/usr/bin/env bash
# Forwards to agentctl's own launcher, which moved into the package: agentctl_trusted.sh <topic> <agentctl args…>
exec bash "$(dirname "${BASH_SOURCE[0]}")/agentctl/bin/agentctl_trusted.sh" "$@"
