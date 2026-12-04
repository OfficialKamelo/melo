#!/bin/sh
# Toets keurder → buitenschoon (29 nov 2026). Zonder venster, netwerk, model, mail, agenda of sleutelhanger.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
nice -n 15 swiftc -Onone -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-keurder-ketting.swift Gedeeld/Keurder.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/JouwRegels.swift Gedeeld/Startpoort.swift Gedeeld/Oplichting.swift Gedeeld/Mandje.swift Gedeeld/Sleutelkast.swift Gedeeld/Kaartbetalen.swift Gedeeld/Buitenschoon.swift Gedeeld/Geheimfilter.swift Gedeeld/Herkomst.swift Gedeeld/Talen.swift -o .toets/toets-keurder-ketting
TZ=Europe/Amsterdam MELO_ZONDER_VENSTER=1 ./.toets/toets-keurder-ketting -AppleLanguages "(nl)"
