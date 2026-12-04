#!/bin/sh
# Toets: lange tekst plakken en typen in het invoerveld (2 dec 2026; toets-plakken.swift en toets-plakken-vorm.swift).
# Startpoort.geplakt, Veldinvoer, Invoerrust (nieuw) en VormStand: zelfde uitkomst als vroeger, < 8 ms op de hoofddraad met
# 100.000 tekens (-O), ontdubbelen buiten de hoofddraad. Zonder venster, netwerk, model of agenda. Een halve minuut.
# WILLEKEUR_ZAAD=<zaad> herhaalt de willekeurige invoer. Exit ≠ 0 bij een fout of als hij niet bouwt.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -D TOETS -D MET_VORM -O -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 \
  toets-plakken.swift $(sh toets-lijst.sh toets-plakken-vorm.swift Invoerrust.swift Veldinvoer.swift Startpoort.swift Willekeur.swift) \
  -o .toets/toets-plakken
TZ=Europe/Amsterdam MELO_ZONDER_VENSTER=1 MELO_TALEN="$(pwd)/Talen" ./.toets/toets-plakken -AppleLanguages "(nl)"
