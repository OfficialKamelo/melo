#!/bin/sh
# iPhone en Mac koppelen (17 nov 2026, MacKoppeling.swift): QR-code, koppelverzoek, lijn en uitvoerder, met
# aanvallen. Op deze Mac, zonder netwerk en zonder de echte Sleutelhanger. Een paar seconden.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -Onone -D TOETS -parse-as-library -target arm64-apple-macos26.0 toets-koppelen.swift Geheimfilter.swift Buitenschoon.swift MacKoppeling.swift Sleutelkast.swift \
  Taakvoorstel.swift Poort.swift Uitgang.swift Oplichting.swift Herkomst.swift Startpoort.swift JouwRegels.swift Talen.swift Keurder.swift -o .toets/toets-koppelen
MELO_ZONDER_VENSTER=1 ./.toets/toets-koppelen -AppleLanguages "(nl)"
