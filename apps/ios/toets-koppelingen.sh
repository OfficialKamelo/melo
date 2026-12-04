#!/bin/sh
# Toetst het herkennen van de koppelingen (Gedeeld/Koppelingen.swift Gedeeld/OpenData.swift Gedeeld/OpenDataHaal.swift Gedeeld/Allergie.swift, Gedeeld/Spraak.swift Gedeeld/Opschonen.swift Gedeeld/Stem.swift Gedeeld/Voorlezen.swift) in de iOS-simulator die nu aan
# staat. Leest niets uit Contacten, Foto's of Muziek. Gebruik een eigen simulator (xcrun simctl create), niet die van een andere klus.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
xcrun --sdk iphonesimulator swiftc -O -parse-as-library -target arm64-apple-ios26.0-simulator \
  toets-koppelingen.swift Gedeeld/Koppelingen.swift Gedeeld/AppleMuziek.swift Gedeeld/OpenData.swift Gedeeld/OpenDataHaal.swift Gedeeld/Allergie.swift Gedeeld/Voorvraag.swift Gedeeld/Rit.swift Gedeeld/ContactGegevens.swift Gedeeld/Herkomst.swift Gedeeld/Spreektekst.swift Gedeeld/Supertonic.swift Gedeeld/Stembron.swift Gedeeld/Beweging.swift Gedeeld/Spraak.swift Gedeeld/Opschonen.swift Gedeeld/Stem.swift Gedeeld/Voorlezen.swift Gedeeld/Talen.swift Gedeeld/Tekstgrootte.swift -o build/toets/toets-koppelingen
xcrun simctl spawn ${SIM:-booted} "$(pwd)/build/toets/toets-koppelingen" -AppleLanguages "(${TAAL:-nl})"
