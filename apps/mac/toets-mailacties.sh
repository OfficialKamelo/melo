#!/bin/sh
# Toetst mail ordenen op de Mac (MailActies.swift, 15 nov 2026): herkennen, welke mails, Graph nagebootst, het Mail.app-script
# als tekst met een nagebootste Mail, nakijken en terugzetten. Zonder netwerk; Mail wordt niet geopend.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -D TOETS -parse-as-library -target arm64-apple-macos26.0 toets-mailacties.swift Talen.swift MailRegels.swift TreinRit.swift Connectors.swift Google.swift AgendaActies.swift Sleutelkast.swift Ruimte.swift MailPeriode.swift MailActies.swift Herkomst.swift AppleNotities.swift Poort.swift Uitgang.swift Oplichting.swift Buitenschoon.swift Geheimfilter.swift Startpoort.swift JouwRegels.swift Keurder.swift -o .toets/toets-mailacties
TZ=Europe/Amsterdam ./.toets/toets-mailacties -AppleLanguages "(nl)"
