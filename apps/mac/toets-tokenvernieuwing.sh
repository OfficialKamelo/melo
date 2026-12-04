#!/bin/sh
# Tokenvernieuwing (17 nov 2026): in een proef nooit naar de echte dienst; met een nagebootste transportlaag één verzoek.
# Zonder netwerk en zonder je Sleutelhanger. Draaien: sh toets-tokenvernieuwing.sh
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-tokenvernieuwing.swift Google.swift AgendaActies.swift Connectors.swift Sleutelkast.swift Talen.swift MailRegels.swift TreinRit.swift Herkomst.swift Ruimte.swift JouwRegels.swift Poort.swift Uitgang.swift Oplichting.swift Buitenschoon.swift Geheimfilter.swift Startpoort.swift MailPeriode.swift Keurder.swift -o .toets/toets-tokenvernieuwing
MELO_TOETS=1 ./.toets/toets-tokenvernieuwing -AppleLanguages "(nl)"
