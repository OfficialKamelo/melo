#!/bin/sh
# Toets voor de webklusjes (Webregels.swift, Webzandbak.swift, Webklusjes.swift, 15 nov 2026). Zonder venster en zonder Dock-icoon;
# raakt je agenda, mail, Safari en Melo-map niet aan. ~1 minuut.
#   sh toets-web.sh                      regels en nep-websites (geen internet)
#   sh toets-web.sh --echt <adres> …     alleen de prijs lezen van echte winkelpagina's, anoniem
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-web.swift Webregels.swift Webzandbak.swift Webklusjes.swift Kluis.swift Sleutelkast.swift KluisInvullen.swift Poort.swift Uitgang.swift Oplichting.swift Herkomst.swift Startpoort.swift JouwRegels.swift Keurder.swift Buitenschoon.swift Geheimfilter.swift -o .toets/toets-web
./.toets/toets-web "$@"
