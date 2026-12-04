#!/bin/sh
# Dagelijkse toets (29 okt 2026): K01–K20 en R01–R30 door de route van de app, met de echte AI van Apple op deze Mac.
# Schrijft niets in Agenda of Herinneringen (elke plankaart wordt afgewezen). Met Gemma: sh gemma-toets.sh dagelijks.
#   sh toets-dagelijks.sh <uitvoer.jsonl> [pogingen] [K01,K02,…]
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -D TOETS -O -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-dagelijks.swift $(sh toets-lijst.sh) -o .toets/toets-dagelijks
[ -n "$ALLEEN_BOUWEN" ] || ./.toets/toets-dagelijks "$@"
