#!/bin/sh
# Toetst agenda en taken na jouw ja (Gedeeld/AgendaActies.swift, 15 nov 2026): uitnodigingen, verzetten, afzeggen, een vrij
# moment, To Do. Nagebootste Graph; geen netwerk, geen EventKit.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -D TOETS -target arm64-apple-macos26.0 toets-agendaacties.swift Gedeeld/Geheimfilter.swift Gedeeld/Buitenschoon.swift Gedeeld/TweeStapTip.swift Gedeeld/NepIMAP.swift Gedeeld/Talen.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift Gedeeld/Startpoort.swift Gedeeld/JouwRegels.swift Gedeeld/MailRegels.swift Gedeeld/TreinRit.swift Gedeeld/Connectors.swift Gedeeld/MeloRegio.swift Gedeeld/Google.swift Gedeeld/Sleutelkast.swift harnas/meeschalend-toets.swift App/Ruimte.swift Gedeeld/Mailbronnen.swift Gedeeld/MailZoeken.swift Gedeeld/MailPeriode.swift Gedeeld/AgendaActies.swift Gedeeld/Eml.swift Gedeeld/ContactGegevens.swift Gedeeld/Herkomst.swift Gedeeld/Keurder.swift -o .toets/toets-agendaacties
TZ=Europe/Amsterdam ./.toets/toets-agendaacties -AppleLanguages "(nl)"
