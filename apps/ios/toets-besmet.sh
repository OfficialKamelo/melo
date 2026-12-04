#!/bin/sh
# Toets van een besmet gesprek (28 nov 2026, gelijk aan melo-mac). Zonder venster.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
nice -n 15 swiftc -Onone -parse-as-library -D TOETS -target arm64-apple-macos26.0 toets-besmet.swift Gedeeld/Veldinvoer.swift Gedeeld/Startpoort.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift Gedeeld/Herkomst.swift Gedeeld/JouwRegels.swift Gedeeld/Talen.swift -o .toets/toets-besmet
TZ=Europe/Amsterdam MELO_ZONDER_VENSTER=1 ./.toets/toets-besmet -AppleLanguages "(nl)"
