#!/bin/sh
# Toets Profielen (28 nov 2026): Wie ben jij?, kaartje, eigen map en Pro-bewijs per profiel. Tijdelijke map, eigen UserDefaults.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-profielen.swift Profielen.swift Zoekbewijs.swift -o .toets/toets-profielen
MELO_ZONDER_VENSTER=1 ./.toets/toets-profielen
