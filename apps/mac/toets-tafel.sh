#!/bin/sh
# Takenmotor stap 1 en 2 (17 nov 2026): tafel reserveren met de testdienst, taakjournaal (SQLite), ondertekend voorstel,
# centen en tijdzones. Op deze Mac, zonder netwerk, model of app. Een paar seconden.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -D TOETS -parse-as-library -target arm64-apple-macos26.0 toets-tafel.swift Tafel.swift Taakvoorstel.swift \
  Taakjournaal.swift Mandje.swift Reizen.swift Talen.swift Poort.swift Uitgang.swift Oplichting.swift Herkomst.swift Startpoort.swift JouwRegels.swift Keurder.swift Buitenschoon.swift Geheimfilter.swift -o .toets/toets-tafel
TZ=Europe/Amsterdam ./.toets/toets-tafel -AppleLanguages "(nl)"
