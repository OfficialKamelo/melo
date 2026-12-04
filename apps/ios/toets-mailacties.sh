#!/bin/sh
# Toetst mail ordenen (Gedeeld/MailActies.swift, 15 nov 2026): herkennen, welke mails, Graph en IMAP nagebootst, nakijken,
# terugzetten, Gmail weigert. Zonder netwerk en zonder Sleutelhanger.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -D TOETS -target arm64-apple-macos26.0 toets-mailacties.swift Gedeeld/Geheimfilter.swift Gedeeld/Buitenschoon.swift Gedeeld/TweeStapTip.swift Gedeeld/NepIMAP.swift Gedeeld/Talen.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift Gedeeld/Startpoort.swift Gedeeld/JouwRegels.swift Gedeeld/MailRegels.swift Gedeeld/TreinRit.swift Gedeeld/Connectors.swift Gedeeld/MeloRegio.swift Gedeeld/Google.swift Gedeeld/AgendaActies.swift Gedeeld/Sleutelkast.swift harnas/meeschalend-toets.swift App/Ruimte.swift Gedeeld/Mailbronnen.swift Gedeeld/MailZoeken.swift Gedeeld/MailPeriode.swift Gedeeld/MailActies.swift Gedeeld/GoedkeuringRegels.swift Gedeeld/Eml.swift Gedeeld/ContactGegevens.swift Gedeeld/Herkomst.swift Gedeeld/Keurder.swift -o .toets/toets-mailacties
TZ=Europe/Amsterdam ./.toets/toets-mailacties -AppleLanguages "(nl)"
