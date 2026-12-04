#!/bin/sh
# Google Agenda en Google Drive op de Mac, alleen lezen (17 nov 2026, Google.swift), gelijk met melo-ios toets-google.sh: een
# nagebootste Google (OAuth.nep) houdt elk verzoek bij. Zonder netwerk, inloggen, Sleutelhanger of venster.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -D TOETS -parse-as-library -target arm64-apple-macos26.0 toets-google.swift Talen.swift MailRegels.swift TreinRit.swift Connectors.swift Google.swift Sleutelkast.swift Ruimte.swift MailPeriode.swift MailActies.swift Herkomst.swift AppleNotities.swift Poort.swift Uitgang.swift Oplichting.swift Buitenschoon.swift Geheimfilter.swift Startpoort.swift JouwRegels.swift AgendaActies.swift GitHubActies.swift BestandActies.swift ChatRoute.swift AppleMuziek.swift Notitie.swift Intentie.swift Keurder.swift -o .toets/toets-google
MELO_ZONDER_VENSTER=1 TZ=Europe/Amsterdam ./.toets/toets-google -AppleLanguages "(nl)"
