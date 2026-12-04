#!/bin/sh
# Toets voor af-mac (8 nov 2026): herstel bij heropenen (bestanden, klaar-kaart), treinvraag naar NS, NS via de relay en
# kapen door reizen en openingstijden. Zonder model en zonder netwerk; schrijft alleen in een tijdelijke map.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -D TOETS -O -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-af.swift $(sh toets-lijst.sh) -o .toets/toets-af
# De zinnen uit de bestaande toetsen, voor de kaaptoets (één per regel).
grep -ohE '"[^"\\]{8,160}"' toets-vorm.swift toets-plannen.swift toets-taken.swift toets-gesprek.swift toets-vangnet.swift toets-koppelingen.swift toets-rekenen.swift toets-bericht.swift toets-connectors.swift toets.swift vangnet.json 2>/dev/null | tr -d '"' | sort -u > .toets/zinnen.txt
ZINNEN="$(pwd)/.toets/zinnen.txt" MELO_TALEN="$(pwd)/Talen" ./.toets/toets-af -AppleLanguages "(nl)"
