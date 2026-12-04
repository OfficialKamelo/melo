#!/bin/sh
# Toets keurder → buitenschoon (29 nov 2026). Zonder venster, netwerk, model, mail, agenda of sleutelhanger.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
nice -n 15 swiftc -Onone -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-keurder-ketting.swift Keurder.swift Talen.swift Kaartbetalen.swift Oplichting.swift Geschiedenis.swift MuseOpslag.swift Mandje.swift Webregels.swift Webzandbak.swift Webklusjes.swift Kluis.swift Sleutelkast.swift KluisInvullen.swift Poort.swift Uitgang.swift Herkomst.swift Buitenschoon.swift Geheimfilter.swift Startpoort.swift JouwRegels.swift -o .toets/toets-keurder-ketting
TZ=Europe/Amsterdam MELO_ZONDER_VENSTER=1 ./.toets/toets-keurder-ketting -AppleLanguages "(nl)"
