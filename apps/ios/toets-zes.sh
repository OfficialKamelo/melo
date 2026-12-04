#!/bin/sh
# Toets voor de zes koppelingen van 13 nov 2026 (toets-zes.swift). Een gewoon Mac-programma: geen simulator, geen venster,
# en een eigen UserDefaults-domein (nooit de instellingen van de echte Melo).
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
xcrun swiftc -O -parse-as-library -module-name ToetsZes \
  toets-zes.swift Gedeeld/Oplichting.swift Gedeeld/Koppelingen.swift Gedeeld/AppleMuziek.swift Gedeeld/OpenData.swift Gedeeld/OpenDataHaal.swift Gedeeld/Allergie.swift Gedeeld/Voorvraag.swift Gedeeld/Rit.swift Gedeeld/ContactGegevens.swift Gedeeld/Herkomst.swift Gedeeld/Spreektekst.swift Gedeeld/Supertonic.swift Gedeeld/Stembron.swift Gedeeld/Beweging.swift Gedeeld/Spraak.swift Gedeeld/Opschonen.swift Gedeeld/Stem.swift Gedeeld/Voorlezen.swift Gedeeld/Talen.swift Gedeeld/Notitie.swift Gedeeld/WhatsAppExport.swift Gedeeld/Eml.swift Gedeeld/Keurder.swift Gedeeld/Buitenschoon.swift Gedeeld/Geheimfilter.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Startpoort.swift Gedeeld/JouwRegels.swift \
  -o build/toets/toets-zes
defaults delete toets-zes >/dev/null 2>&1 || true
./build/toets/toets-zes -AppleLanguages "(${TAAL:-nl})"
