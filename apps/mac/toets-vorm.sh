#!/bin/sh
# Toetst de invoer die een kaart wordt (Vorm.swift) op deze Mac. Zonder model, schrijft niets in je agenda. Een paar seconden.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -D TOETS -O -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-vorm.swift $(sh toets-lijst.sh) -o .toets/toets-vorm
MELO_TALEN="$(pwd)/Talen" ./.toets/toets-vorm ${TAAL:+-AppleLanguages "($TAAL)"}
