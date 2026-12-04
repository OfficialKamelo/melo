#!/bin/sh
# De lijn over het netwerk (17 nov 2026, Gedeeld/MacLijnNet.swift): koppelen en een taak via localhost. Zonder de echte
# Sleutelhanger, zonder Bonjour (een vaste poort op 127.0.0.1). Een paar seconden.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -Onone -D TOETS -parse-as-library -target arm64-apple-macos26.0 toets-lijnnet.swift Gedeeld/Geheimfilter.swift Gedeeld/Buitenschoon.swift Gedeeld/MacLijnNet.swift Gedeeld/MacKoppeling.swift \
  Gedeeld/Sleutelkast.swift Gedeeld/Taakvoorstel.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift Gedeeld/Herkomst.swift Gedeeld/Startpoort.swift Gedeeld/JouwRegels.swift Gedeeld/Talen.swift Gedeeld/Keurder.swift -o build/toets/toets-lijnnet
MELO_ZONDER_VENSTER=1 ./build/toets/toets-lijnnet -AppleLanguages "(nl)"
