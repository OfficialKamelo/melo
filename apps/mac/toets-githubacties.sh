#!/bin/sh
# Toetst GitHub na jouw ja (GitHubActies.swift, 15 nov 2026): nagebootste GitHub, geen netwerk.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -D TOETS -parse-as-library -target arm64-apple-macos26.0 toets-githubacties.swift Talen.swift MailRegels.swift TreinRit.swift Connectors.swift Google.swift Sleutelkast.swift Ruimte.swift MailPeriode.swift AgendaActies.swift GitHubActies.swift Herkomst.swift Poort.swift Uitgang.swift Oplichting.swift Buitenschoon.swift Geheimfilter.swift Startpoort.swift JouwRegels.swift Keurder.swift -o .toets/toets-githubacties
TZ=Europe/Amsterdam ./.toets/toets-githubacties -AppleLanguages "(nl)"
