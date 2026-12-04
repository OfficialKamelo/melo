#!/bin/sh
# Ja op een voorstel op de Mac door de poort (VoorstelPoort in Voorstellen.swift, 16 nov 2026): nul aanroepen zonder tik, met
# een ander voorstel, dubbel tikken, een regel tussendoor en in een proef; alleen een knop met het id voert uit.
# Zonder venster, agenda of Mail.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -D TOETS -target arm64-apple-macos26.0 toets-voorstellen-mac.swift Voorstellen.swift Poort.swift Uitgang.swift Oplichting.swift Startpoort.swift JouwRegels.swift Dringend.swift Betalen.swift Talen.swift Koppelingen.swift AppleMuziek.swift Rit.swift Rekenen.swift Herkomst.swift Keurder.swift Buitenschoon.swift Geheimfilter.swift -o .toets/toets-voorstellen-mac
MELO_ZONDER_VENSTER=1 ./.toets/toets-voorstellen-mac
