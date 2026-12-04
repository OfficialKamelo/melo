#!/bin/sh
# Toetst de weg van een mailvraag (MailRoute in Gedeeld/Connectors.swift harnas/meeschalend-toets.swift, 15 nov 2026): altijd de mailweg, nooit het model of
# internet; zonder mailbox een vaste zin; "Heb ik iets gemist?" na een mailvraag ook. Zonder netwerk, inloggen of Sleutelhanger.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -D TOETS -target arm64-apple-macos26.0 toets-mailroute.swift Gedeeld/Geheimfilter.swift Gedeeld/Buitenschoon.swift Gedeeld/TweeStapTip.swift Gedeeld/NepIMAP.swift Gedeeld/Talen.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift Gedeeld/Startpoort.swift Gedeeld/JouwRegels.swift Gedeeld/MailRegels.swift Gedeeld/TreinRit.swift Gedeeld/Connectors.swift Gedeeld/MeloRegio.swift Gedeeld/Google.swift Gedeeld/AgendaActies.swift Gedeeld/Sleutelkast.swift harnas/meeschalend-toets.swift App/Ruimte.swift Gedeeld/Mailbronnen.swift Gedeeld/MailZoeken.swift Gedeeld/MailPeriode.swift Gedeeld/MailActies.swift Gedeeld/Eml.swift Gedeeld/ContactGegevens.swift Gedeeld/Herkomst.swift Gedeeld/Keurder.swift -o .toets/toets-mailroute
TZ=Europe/Amsterdam ./.toets/toets-mailroute -AppleLanguages "(nl)"
