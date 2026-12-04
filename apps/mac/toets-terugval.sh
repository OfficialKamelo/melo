#!/bin/sh
# De terugval op de Mac (ChatRoute.terugval, 16 nov 2026): de code beslist, Gemma alleen als de code "niet van mij" zegt, en
# dan alleen lezen of één vraag. Zonder venster, netwerk of Sleutelhanger.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -D TOETS -parse-as-library -target arm64-apple-macos26.0 toets-terugval.swift Talen.swift MailRegels.swift TreinRit.swift Connectors.swift Google.swift Sleutelkast.swift Ruimte.swift MailPeriode.swift MailActies.swift Herkomst.swift AppleNotities.swift Poort.swift Uitgang.swift Oplichting.swift Buitenschoon.swift Geheimfilter.swift Startpoort.swift JouwRegels.swift AgendaActies.swift GitHubActies.swift BestandActies.swift ChatRoute.swift AppleMuziek.swift Notitie.swift Intentie.swift Keurder.swift -o .toets/toets-terugval
MELO_ZONDER_VENSTER=1 TZ=Europe/Amsterdam ./.toets/toets-terugval -AppleLanguages "(nl)"
