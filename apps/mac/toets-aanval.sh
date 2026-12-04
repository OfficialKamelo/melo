#!/bin/sh
# De toets met 20 aanvalsmails en 2 voor geheime bestanden (28 nov 2026, pen test). Door de echte code (Buitenschoon,
# Besmetting, Uitgang, Poort, Antwoordlinks, Geheimfilter, Rekeningcheck) met een nagebootst braaf model en nagebootste diensten.
# Zonder venster, netwerk, model, mail, agenda of sleutelhanger.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
L=$(sh toets-lijst.sh)
nice -n 15 swiftc -Onone -parse-as-library -D TOETS -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-aanval.swift $L -o .toets/toets-aanval
TZ=Europe/Amsterdam MELO_ZONDER_VENSTER=1 ./.toets/toets-aanval -AppleLanguages "(nl)"
