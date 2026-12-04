#!/bin/sh
# Toets van de regels voor een kaart uit tekst van buiten (28 nov 2026). Zonder venster (MELO_ZONDER_VENSTER=1).
set -e
cd "$(dirname "$0")"
mkdir -p .toets
nice -n 15 swiftc -Onone -parse-as-library -target arm64-apple-macos26.0 toets-kaartbuiten.swift MuseOpslag.swift Geschiedenis.swift Beweging.swift Stappen.swift Goedkeuring.swift GoedkeuringRegels.swift BuitenDeApp.swift MeloKleur.swift Bezig.swift MeloOrb.swift Talen.swift Poort.swift Uitgang.swift Oplichting.swift Herkomst.swift Startpoort.swift JouwRegels.swift -o .toets/toets-kaartbuiten
MELO_ZONDER_VENSTER=1 ./.toets/toets-kaartbuiten -AppleLanguages "(nl)"
