#!/bin/sh
# Toetst Datumfeiten (Vorm.swift) en Denklek (Sessie.swift) op deze Mac, in het Nederlands. Zonder model, schrijft niets in je agenda.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -D TOETS -O -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-datums.swift $(sh toets-lijst.sh) -o .toets/toets-datums
MELO_TALEN="$(pwd)/Talen" ./.toets/toets-datums -AppleLanguages "(${TAAL:-nl})"
