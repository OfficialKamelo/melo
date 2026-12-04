#!/bin/sh
# Toetst agenda en taken na jouw ja op de Mac (AgendaActies.swift, 15 nov 2026, gelijk aan melo-ios): uitnodigingen,
# verzetten, afzeggen, een vrij moment, To Do. Nagebootste Graph; geen netwerk.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -D TOETS -parse-as-library -target arm64-apple-macos26.0 toets-agendaacties.swift Talen.swift MailRegels.swift TreinRit.swift Connectors.swift Google.swift Sleutelkast.swift Ruimte.swift MailPeriode.swift AgendaActies.swift Herkomst.swift Poort.swift Uitgang.swift Oplichting.swift Buitenschoon.swift Geheimfilter.swift Startpoort.swift JouwRegels.swift Keurder.swift -o .toets/toets-agendaacties
TZ=Europe/Amsterdam ./.toets/toets-agendaacties -AppleLanguages "(nl)"
