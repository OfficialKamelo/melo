#!/bin/sh
# Toetst mail uit een tijdvak op de Mac (MailPeriode.swift, 15 nov 2026): het tijdvak uit de vraag, wat Melo bij Outlook
# opvraagt, het overzicht in groepen en het Mail.app-script (alleen als tekst; Mail wordt niet geopend). Zonder netwerk.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-mailperiode.swift Talen.swift MailRegels.swift TreinRit.swift Connectors.swift Google.swift AgendaActies.swift Sleutelkast.swift JouwRegels.swift Poort.swift Uitgang.swift Oplichting.swift Buitenschoon.swift Geheimfilter.swift Startpoort.swift Ruimte.swift MailPeriode.swift Herkomst.swift AppleNotities.swift MailAppleScript.swift MailMac.swift Keurder.swift -o .toets/toets-mailperiode
TZ=Europe/Amsterdam ./.toets/toets-mailperiode -AppleLanguages "(nl)"
