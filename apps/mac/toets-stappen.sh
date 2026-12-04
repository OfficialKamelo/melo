#!/bin/sh
# Toetst Stappen.swift (tijd, tellen, omschrijvingen) en Goedkeuring.swift GoedkeuringRegels.swift BuitenDeApp.swift MeloKleur.swift Bezig.swift MeloOrb.swift (welke acties een kaart vragen). Zonder model.
#   sh toets-stappen.sh          TAAL=en sh toets-stappen.sh
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-stappen.swift Beweging.swift Stappen.swift Goedkeuring.swift GoedkeuringRegels.swift BuitenDeApp.swift MeloKleur.swift Bezig.swift MeloOrb.swift Talen.swift Poort.swift Uitgang.swift Oplichting.swift Herkomst.swift Startpoort.swift JouwRegels.swift Geschiedenis.swift MuseOpslag.swift Keurder.swift Buitenschoon.swift Geheimfilter.swift -o .toets/toets-stappen
./.toets/toets-stappen -AppleLanguages "(${TAAL:-nl})"
