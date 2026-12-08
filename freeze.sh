#!/usr/bin/env bash

# Regenerate cabal.project.freeze from the flake's package set, so cabal
# builds pin exactly what the nix build uses. Run after changing flake.lock.

set -Eeuo pipefail

cd "$(dirname "$0")"

nix develop --command bash -c '
  constraints=$(ghc-pkg list --global --simple-output \
    | tr " " "\n" \
    | sed -nE "s/^(.*)-([0-9.]+)$/--constraint=any.\1==\2/p" \
    | grep -vE "any\.(rts|ghc|ghc-[a-z-]+|ghci)==")
  rm -f cabal.project.freeze
  # shellcheck disable=SC2086
  cabal freeze $constraints
'
