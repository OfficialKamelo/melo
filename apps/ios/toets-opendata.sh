#!/bin/sh
# Gratis open data (17 nov 2026): RDW, Luchtmeetnet, Open Food Facts, TMDB. Zonder netwerk, een paar seconden.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-opendata.swift Gedeeld/OpenData.swift Gedeeld/Allergie.swift Gedeeld/Talen.swift -o build/toets/toets-opendata
TZ=Europe/Amsterdam ./build/toets/toets-opendata -AppleLanguages "(nl)"
