#!/bin/sh
# Toetst ConnectorRegio (Gedeeld/ConnectorRegio.swift): de volgorde van de connectors per land, zes boven Meer, niets weg.
# Zonder netwerk, inloggen, echte Sleutelhanger of venster.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -D TOETS -target arm64-apple-macos26.0 toets-connectorregio.swift Gedeeld/Geheimfilter.swift Gedeeld/Buitenschoon.swift Gedeeld/TweeStapTip.swift Gedeeld/ConnectorRegio.swift Gedeeld/NepIMAP.swift Gedeeld/Talen.swift Gedeeld/MailRegels.swift Gedeeld/TreinRit.swift Gedeeld/Connectors.swift harnas/meeschalend-toets.swift Gedeeld/MeloRegio.swift Gedeeld/Google.swift Gedeeld/AgendaActies.swift Gedeeld/JouwRegels.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift Gedeeld/Startpoort.swift Gedeeld/Sleutelkast.swift App/Ruimte.swift Gedeeld/Mailbronnen.swift Gedeeld/MailZoeken.swift Gedeeld/MailPeriode.swift Gedeeld/Eml.swift Gedeeld/ContactGegevens.swift Gedeeld/Herkomst.swift Gedeeld/Keurder.swift -o .toets/toets-connectorregio
MELO_ZONDER_VENSTER=1 ./.toets/toets-connectorregio -AppleLanguages "(nl)"
