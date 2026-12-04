#!/bin/sh
# Takenmotor stap 1 en 2 (17 nov 2026): tafel reserveren met de testdienst, taakjournaal (SQLite), ondertekend voorstel,
# centen en tijdzones. Op deze Mac, zonder netwerk, model of app. Een paar seconden.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -D TOETS -parse-as-library -target arm64-apple-macos26.0 toets-tafel.swift Gedeeld/Geheimfilter.swift Gedeeld/Buitenschoon.swift Gedeeld/Tafel.swift Gedeeld/Taakvoorstel.swift \
  Gedeeld/Taakjournaal.swift Gedeeld/Mandje.swift Gedeeld/Reizen.swift Gedeeld/Talen.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift Gedeeld/Herkomst.swift Gedeeld/Startpoort.swift Gedeeld/JouwRegels.swift Gedeeld/Keurder.swift -o build/toets/toets-tafel
TZ=Europe/Amsterdam ./build/toets/toets-tafel -AppleLanguages "(nl)"
