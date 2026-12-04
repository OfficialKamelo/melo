#!/bin/sh
# Toets aanval (28 nov 2026, gelijk aan melo-mac veilig-mac). Zonder venster, netwerk, model, mail, agenda of sleutelhanger.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
nice -n 15 swiftc -Onone -parse-as-library -D TOETS -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-aanval.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Herkomst.swift Gedeeld/Startpoort.swift Gedeeld/JouwRegels.swift Gedeeld/Talen.swift Gedeeld/Buitenschoon.swift Gedeeld/Geheimfilter.swift Gedeeld/Veldinvoer.swift Gedeeld/Antwoordlinks.swift Gedeeld/Rekeningcheck.swift Gedeeld/Dringend.swift Gedeeld/Betalen.swift Gedeeld/Intentpoort.swift Gedeeld/Oplichting.swift -o .toets/toets-aanval
TZ=Europe/Amsterdam MELO_ZONDER_VENSTER=1 ./.toets/toets-aanval -AppleLanguages "(nl)"
