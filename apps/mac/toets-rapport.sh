#!/bin/sh
# Toetst de fouten uit de test van 22 okt (Nakijken.swift en de reparaties in Plannen, Zoeken en Melo) met de echte AI van
# Apple op deze Mac. Schrijft niets in je agenda en raakt je profiel niet. ~3 minuten.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -D TOETS -O -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-rapport.swift $(sh toets-lijst.sh) -o .toets/toets-rapport
./.toets/toets-rapport
