#!/bin/sh
# De snelle takenmotor (18 nov 2026, App/SnelMotor.swift, SNEL-TAAKMOTOR.md): de prompt van Taakmotor met en zonder
# -prefixCache. Op deze Mac, zonder netwerk, model of app. Een paar seconden.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -Onone -D TOETS -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-snelmotor.swift Gedeeld/Geheimfilter.swift Gedeeld/Buitenschoon.swift Gedeeld/Taakmotor.swift \
  Gedeeld/Termijnen.swift Gedeeld/Talen.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift Gedeeld/Herkomst.swift Gedeeld/Startpoort.swift Gedeeld/JouwRegels.swift Gedeeld/Betalen.swift  Gedeeld/Keurder.swift \
  -o build/toets/toets-snelmotor
TZ=Europe/Amsterdam ./build/toets/toets-snelmotor -AppleLanguages "(nl)"
