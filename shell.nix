# NixOS only: the toolchain for this repo, and the tools agentctl and its sandboxes run.
# Enter it with `nix-shell`, or let direnv load it (`direnv allow`, .envrc).
# The sandboxes hide $HOME but reach /nix/store, so nothing needs a system-wide install.
# Claude Code is not here: it updates too often to pin. Use your own install.
let
  # The frontend's shell.nix pins the same nixpkgs, so both repos run the same versions.
  pkgs = import (fetchTarball {
    url = "https://github.com/NixOS/nixpkgs/archive/278fc0985ac9e8660f513971a9192699f0b63dd1.tar.gz";
    sha256 = "1rbip3szyzw8wwnl0l9ifzchbysqy67h3cjk50iq6dm8y6qi232j";
  }) { };
in
pkgs.mkShell {
  packages = with pkgs; [
    dart
    just
    zsh
    bash
    git
    gh
    jq
    curl
    lcov
    bubblewrap
    socat
  ];
}
