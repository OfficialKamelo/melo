#!/bin/sh
# Toetst Apple Music (AppleMuziek.swift) met een nagebootste MusicKit, plus de weg in ChatRoute en de kaart.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -D TOETS -parse-as-library -target arm64-apple-macos26.0 toets-applemuziek.swift KoppelKaart.swift Talen.swift MailRegels.swift TreinRit.swift Connectors.swift Google.swift Sleutelkast.swift Ruimte.swift MailPeriode.swift MailActies.swift Herkomst.swift AppleNotities.swift Poort.swift Uitgang.swift Oplichting.swift Buitenschoon.swift Geheimfilter.swift Startpoort.swift JouwRegels.swift AgendaActies.swift GitHubActies.swift BestandActies.swift ChatRoute.swift AppleMuziek.swift Intentie.swift Notitie.swift Keurder.swift -o .toets/toets-applemuziek
MELO_ZONDER_VENSTER=1 TZ=Europe/Amsterdam ./.toets/toets-applemuziek -AppleLanguages "(nl)"
