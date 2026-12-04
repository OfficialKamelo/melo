#!/bin/sh
# Toetst Mail beantwoorden en opruimen (App/MailVoorstellen.swift): welke mail een antwoord krijgt, wat opgeruimd mag worden,
# het antwoord van Microsoft lezen, en sinds 8 nov hetzelfde voor Gmail en iCloud Mail (nagebootst: vaste JSON zoals de Gmail
# API, en NepIMAP) plus het concept voor Mail. Zonder netwerk of inloggen.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
# Alleen OutlookMail uit MailVoorstellen.swift: de rest hangt aan de app.
{ echo 'import Foundation'; awk '/^enum OutlookMail/,/^}/' App/MailVoorstellen.swift; } > .toets/outlookmail.swift
swiftc -O -parse-as-library -D TOETS -target arm64-apple-macos26.0 toets-mailvoorstel.swift Gedeeld/Geheimfilter.swift Gedeeld/Buitenschoon.swift Gedeeld/TweeStapTip.swift .toets/outlookmail.swift Gedeeld/Talen.swift Gedeeld/MailRegels.swift \
  Gedeeld/TreinRit.swift Gedeeld/Connectors.swift Gedeeld/MeloRegio.swift Gedeeld/Google.swift Gedeeld/AgendaActies.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift Gedeeld/JouwRegels.swift Gedeeld/Startpoort.swift Gedeeld/Sleutelkast.swift harnas/meeschalend-toets.swift App/Ruimte.swift Gedeeld/Mailbronnen.swift Gedeeld/MailZoeken.swift Gedeeld/MailPeriode.swift Gedeeld/Eml.swift Gedeeld/NepIMAP.swift Gedeeld/ContactGegevens.swift Gedeeld/Herkomst.swift  Gedeeld/Keurder.swift \
  -o .toets/toets-mailvoorstel
./.toets/toets-mailvoorstel -AppleLanguages "(nl)"
