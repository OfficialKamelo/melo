#!/bin/sh
# De startpoort (17 nov 2026, Startpoort.swift): geplakte, gedeelde of doorgestuurde tekst start of keurt nooit zelf een taak
# goed. Met injectievoorbeelden, zonder netwerk, model of app. Bouwt met de gedeelde lijst (toets-lijst.sh).
set -e
cd "$(dirname "$0")"
mkdir -p .toets
L=$(sh toets-lijst.sh Termijnen.swift Taakmotor.swift)
nice -n 15 swiftc -Onone -parse-as-library -D TOETS -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-startpoort.swift $L -o .toets/toets-startpoort
TZ=Europe/Amsterdam MELO_ZONDER_VENSTER=1 ./.toets/toets-startpoort -AppleLanguages "(nl)"
