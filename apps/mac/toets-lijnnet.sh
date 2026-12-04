#!/bin/sh
# De lijn over het netwerk (17 nov 2026, MacLijnNet.swift): koppelen en een taak via localhost. Zonder de echte
# Sleutelhanger, zonder Bonjour (een vaste poort op 127.0.0.1). Een paar seconden.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -Onone -D TOETS -parse-as-library -target arm64-apple-macos26.0 toets-lijnnet.swift Geheimfilter.swift Buitenschoon.swift MacLijnNet.swift MacKoppeling.swift \
  Sleutelkast.swift Taakvoorstel.swift Poort.swift Uitgang.swift Oplichting.swift Herkomst.swift Startpoort.swift JouwRegels.swift Talen.swift Keurder.swift -o .toets/toets-lijnnet
MELO_ZONDER_VENSTER=1 ./.toets/toets-lijnnet -AppleLanguages "(nl)"
