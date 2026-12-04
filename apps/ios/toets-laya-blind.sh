#!/bin/sh
# Blinde toets voor de vier Laya-ideeën (AllesZoeken, KlaarKaart, Voorkeuren, Samenhang). Zonder venster, zonder netwerk.
#   sh toets-laya-blind.sh                       (iPhone: nieuwe bestanden in Gedeeld/, Ophalen en Vervangen in App/)
#   WILLEKEUR_ZAAD=123 WILLEKEUR_AANTAL=5000 sh toets-laya-blind.sh   dezelfde run opnieuw, of langer
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
MELO_TOETS=1 nice -n 15 swiftc -O -parse-as-library -target arm64-apple-macos26.0 \
  toets-laya-blind.swift Willekeur.swift \
  Gedeeld/AllesZoeken.swift Gedeeld/Samenhang.swift Gedeeld/Voorkeuren.swift Gedeeld/KlaarKaart.swift \
  App/Ophalen.swift App/Vervangen.swift Gedeeld/Talen.swift \
  -o build/toets/toets-laya-blind
MELO_TOETS=1 MELO_ZONDER_VENSTER=1 ./build/toets/toets-laya-blind
