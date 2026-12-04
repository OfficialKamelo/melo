#!/bin/sh
# Toetst Gedeeld/HerinnerGesprek.swift (17 nov): opvulling, ontbrekende tijd, vervolg op een open kaart, verzetten/weghalen.
# Alleen Foundation: bouwt en draait als gewoon programma op de Mac, zonder simulator, model of agenda. Een paar seconden.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
xcrun swiftc -O -parse-as-library -target arm64-apple-macos26.0 -module-name ToetsHerinner \
  Gedeeld/HerinnerGesprek.swift toets-herinner.swift toets-herinner-main.swift -o build/toets/toets-herinner
./build/toets/toets-herinner
