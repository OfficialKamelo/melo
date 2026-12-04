#!/bin/sh
# Toetst NepOpruimen (Gedeeld/Connectors.swift harnas/meeschalend-toets.swift, 15 nov): nep-sleutels van een proef weg, echte sleutels blijven, en de
# Microsoft-schakelaars alleen uit als de Microsoft-sleutel nep was. Met Sleutelhanger.geheugen: de echte Sleutelhanger
# van de Mac wordt niet aangeraakt.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -D TOETS -target arm64-apple-macos26.0 toets-nepopruimen.swift Gedeeld/Geheimfilter.swift Gedeeld/Buitenschoon.swift Gedeeld/TweeStapTip.swift Gedeeld/NepIMAP.swift Gedeeld/Talen.swift Gedeeld/MailRegels.swift Gedeeld/TreinRit.swift Gedeeld/Connectors.swift Gedeeld/MeloRegio.swift Gedeeld/Google.swift Gedeeld/AgendaActies.swift Gedeeld/JouwRegels.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift Gedeeld/Startpoort.swift Gedeeld/Sleutelkast.swift harnas/meeschalend-toets.swift App/Ruimte.swift Gedeeld/Mailbronnen.swift Gedeeld/MailZoeken.swift Gedeeld/MailPeriode.swift Gedeeld/ContactGegevens.swift Gedeeld/Herkomst.swift Gedeeld/Eml.swift Gedeeld/Keurder.swift -o .toets/toets-nepopruimen
./.toets/toets-nepopruimen -AppleLanguages "(nl)"
