#!/bin/sh
# Toets Denkplek + EigenServer (28 nov 2026). Geen netwerk, geen echte gegevens, zonder venster.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-altijdkluis.swift AltijdKluis.swift Antwoordvorm.swift Denkplek.swift DenkplekMelder.swift EigenServer.swift MeloStappen.swift Streepjes.swift Talen.swift -o .toets/toets-altijdkluis
MELO_ZONDER_VENSTER=1 ./.toets/toets-altijdkluis -AppleLanguages "(nl)"
