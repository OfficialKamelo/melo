#!/bin/sh
# De startpoort (17 nov 2026, Gedeeld/Startpoort.swift): geplakte, gedeelde of doorgestuurde tekst start of keurt nooit zelf
# een taak goed, en de poort houdt plannen zonder tik tegen. Op deze Mac, zonder netwerk, model of app. De takenmotor zelf
# toetst melo-mac (toets-startpoort.sh daar, met dezelfde Taakmotor-regels).
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -Onone -D TOETS -D ZONDER_MOTOR -parse-as-library -target arm64-apple-macos26.0 toets-startpoort.swift Gedeeld/Startpoort.swift Gedeeld/Intentpoort.swift \
  Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Herkomst.swift Gedeeld/JouwRegels.swift Gedeeld/Talen.swift Gedeeld/Oplichting.swift -o build/toets/toets-startpoort
swiftc -Onone -D TOETS -D ZONDER_MOTOR -parse-as-library -target arm64-apple-macos26.0 toets-startpoort.swift Gedeeld/Startpoort.swift Gedeeld/Intentpoort.swift \
  Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Keurder.swift Gedeeld/Buitenschoon.swift Gedeeld/Geheimfilter.swift Gedeeld/Herkomst.swift Gedeeld/JouwRegels.swift Gedeeld/Talen.swift Gedeeld/Oplichting.swift -o build/toets/toets-startpoort
TZ=Europe/Amsterdam ./build/toets/toets-startpoort -AppleLanguages "(nl)"
