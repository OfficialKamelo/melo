#!/bin/sh
# Toetst keuze 5 van de maker (8 nov): thuis- en werkstation. "trein naar huis" herkennen (NS.huisWerk), stations zoeken
# (NS.zoekLijst) en welke trein de dagstart noemt (Dagstart.treinPlan, kiesRit, de regel in de melding). Op de Mac, zonder
# netwerk: de stations komen uit toets-ns/ns-stations.json.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -D TOETS -target arm64-apple-macos26.0 toets-stations.swift Gedeeld/Geheimfilter.swift Gedeeld/Buitenschoon.swift Gedeeld/TweeStapTip.swift Gedeeld/NepIMAP.swift Gedeeld/Talen.swift Gedeeld/MailRegels.swift Gedeeld/TreinRit.swift Gedeeld/Connectors.swift Gedeeld/MeloRegio.swift Gedeeld/Google.swift Gedeeld/AgendaActies.swift Gedeeld/JouwRegels.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift Gedeeld/Startpoort.swift Gedeeld/Sleutelkast.swift harnas/meeschalend-toets.swift App/Ruimte.swift Gedeeld/Mailbronnen.swift Gedeeld/MailZoeken.swift Gedeeld/MailPeriode.swift Gedeeld/Eml.swift Gedeeld/ContactGegevens.swift Gedeeld/Herkomst.swift Gedeeld/Ochtend.swift Gedeeld/ProactiefRegels.swift Gedeeld/Vlucht.swift Gedeeld/Keurder.swift -o .toets/toets-stations
./.toets/toets-stations -AppleLanguages "(nl)"
