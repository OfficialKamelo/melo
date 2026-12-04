#!/bin/sh
# Toets nacontrole (29 nov 2026): AltijdKluis (zinnen, lijn, systeem), Antwoordlinks, Buitenschoon.zin en SnelAntwoord.
# Aparte toetsschrijver (docs/testen/TOETS-EERST.md). Geen netwerk, geen model, zonder venster.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-nacontrole.swift AltijdKluis.swift Antwoordvorm.swift Denkplek.swift DenkplekMelder.swift EigenServer.swift MeloStappen.swift Streepjes.swift Antwoordlinks.swift Buitenschoon.swift Geheimfilter.swift Herkomst.swift SnelAntwoord.swift Talen.swift -o .toets/toets-nacontrole
MELO_ZONDER_VENSTER=1 ./.toets/toets-nacontrole -AppleLanguages "(nl)"
