#!/bin/sh
# Stap 3 (16 nov 2026), gelijk met melo-ios: de echte routebeslissing (ChatRoute.swift) over Toetsen/scenarios-connectors.tsv,
# mail ordenen met een nagebootste Outlook, en de poort. Zonder venster, netwerk of echte Sleutelhanger (Sleutelhanger.geheugen).
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -D TOETS -parse-as-library -target arm64-apple-macos26.0 toets-scenarios.swift Talen.swift MailRegels.swift TreinRit.swift Connectors.swift Google.swift Sleutelkast.swift Ruimte.swift MailPeriode.swift MailActies.swift Herkomst.swift AppleNotities.swift Poort.swift Uitgang.swift Oplichting.swift Buitenschoon.swift Geheimfilter.swift Startpoort.swift JouwRegels.swift AgendaActies.swift GitHubActies.swift BestandActies.swift ChatRoute.swift AppleMuziek.swift Intentie.swift Notitie.swift Keurder.swift -o .toets/toets-scenarios
MELO_ZONDER_VENSTER=1 TZ=Europe/Amsterdam ./.toets/toets-scenarios "$@" -AppleLanguages "(nl)"
