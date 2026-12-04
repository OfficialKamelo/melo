#!/bin/sh
# Toetst Wacht op jou, Geschiedenis en de statusregel (Geschiedenis.swift, Goedkeuring.swift, MuseOpslag.swift). Zonder model,
# zonder venster, alles in het geheugen. sh toets-wachtopjou.sh
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-wachtopjou.swift Geschiedenis.swift MuseOpslag.swift Beweging.swift Stappen.swift Goedkeuring.swift GoedkeuringRegels.swift BuitenDeApp.swift MeloKleur.swift Bezig.swift MeloOrb.swift Talen.swift Poort.swift Uitgang.swift Oplichting.swift Herkomst.swift Startpoort.swift JouwRegels.swift -o .toets/toets-wachtopjou
MELO_ZONDER_VENSTER=1 ./.toets/toets-wachtopjou -AppleLanguages "(nl)"
