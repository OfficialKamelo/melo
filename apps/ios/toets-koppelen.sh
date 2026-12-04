#!/bin/sh
# iPhone en Mac koppelen (17 nov 2026, Gedeeld/MacKoppeling.swift): QR-code, koppelverzoek, lijn en uitvoerder, met
# aanvallen. Op deze Mac, zonder netwerk en zonder de echte Sleutelhanger. Een paar seconden.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -Onone -D TOETS -parse-as-library -target arm64-apple-macos26.0 toets-koppelen.swift Gedeeld/Geheimfilter.swift Gedeeld/Buitenschoon.swift Gedeeld/MacKoppeling.swift Gedeeld/Sleutelkast.swift \
  Gedeeld/Taakvoorstel.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift Gedeeld/Herkomst.swift Gedeeld/Startpoort.swift Gedeeld/JouwRegels.swift Gedeeld/Talen.swift Gedeeld/Keurder.swift -o build/toets/toets-koppelen
MELO_ZONDER_VENSTER=1 ./build/toets/toets-koppelen -AppleLanguages "(nl)"
