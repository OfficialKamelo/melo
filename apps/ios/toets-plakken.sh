#!/bin/sh
# Toets: lange tekst plakken en typen in het invoerveld (2 dec 2026; toets-plakken.swift, gelijk aan melo-mac).
# Startpoort.geplakt, Veldinvoer en Invoerrust (nieuw): zelfde uitkomst als vroeger, < 8 ms op de hoofddraad met 100.000
# tekens (-O), ontdubbelen buiten de hoofddraad. Op de Mac, zonder venster, netwerk, model of agenda; geen simulator.
# De typkaart (VormStand) staat in toets-plakken-vorm.sh (simulator). WILLEKEUR_ZAAD=<zaad> herhaalt de willekeurige invoer.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
nice -n 15 swiftc -O -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 \
  toets-plakken.swift Willekeur.swift Gedeeld/Invoerrust.swift Gedeeld/Veldinvoer.swift Gedeeld/Startpoort.swift Gedeeld/Talen.swift \
  -o .toets/toets-plakken
TZ=Europe/Amsterdam MELO_ZONDER_VENSTER=1 ./.toets/toets-plakken -AppleLanguages "(nl)"
